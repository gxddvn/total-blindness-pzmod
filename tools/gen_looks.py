#!/usr/bin/env python3
"""Generates the layers the player's own look is put together from (design D11): the body by region, hair, beards,
clothes and the weapon in hand (D14), each rendered from the installed game's own models and animations in every pose
and facing the player's figure takes, packed into textures (media/ui/TotalBlindness/Look/*.png: a layer's own, or as
few as hold it; the body's parts share theirs) with their places in client/TotalBlindness/LookFrames.lua, and what
the mod needs to choose and tone them in client/TotalBlindness/LookData.lua.

A layer holds only its own pixels where the body does not hide them, lit but colourless (grey shading); the mod
multiplies each by a tone taken from what the player wears (skin, hair colour, the item's texture and tint), draws
every layer's halo first (one white outline around the whole figure), a thin dark edge, then the layers in order.
Clothes that are meshes come in classes (a jacket, a long coat, trousers, a cap...): each item draws as its class's
mesh, hiding the body regions the game hides under it. Clothes that are textures on the body (T-shirts, shirts,
dresses, shoes) give their tone to the regions they cover.

Frames are RES times as fine as zoom 1 with 2x tiles (192 px a level there), as tools/gen_figures.py's; halos at half
that. The light is symmetric about the camera's axis, so in a stride a facing and its mirror image (east and south,
south-west and north-east, west and north) share frames: the mod flips them half a cycle on. Poses held still and
swings render all eight facings (a mirror image would be the other knee, the other hand), as do bags worn on one side
and the weapon in the right hand.

Usage (needs the game installed; about an hour on all cores):
    python3 tools/gen_looks.py [--cache FRAMES.bin]   # keeps the rendered frames there, or packs them again from it
    python3 tools/gen_looks.py --preview OUT.png --look woman|man [--pose walk --frame 3 --direction 4]
    python3 tools/gen_looks.py --check OUT.png --look man ...   # the same figure, from the generated textures
"""
import argparse
import glob
import hashlib
import math
import multiprocessing
import os
import pickle
import re
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_figure as rf  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(ROOT, "Contents", "mods", "TotalBlindness", "42", "media")
LOOK_DIR = os.path.join(MOD, "ui", "TotalBlindness", "Look")
TEXTURE_PREFIX = "media/ui/TotalBlindness/Look/"
FRAMES_LUA = os.path.join(MOD, "lua", "client", "TotalBlindness", "LookFrames.lua")
DATA_LUA = os.path.join(MOD, "lua", "client", "TotalBlindness", "LookData.lua")

CANVAS = (260, 260)
ANCHOR = (130, 221)             # the feet, as tools/gen_figures.py's frames
LIGHT = (0.35, 0.35, 0.868)     # from above, straight from the camera's side: the same for a facing and its mirror
OUTLINE, GAP = 2, 1             # the people's outline (white, px) and the dark gap inside it, at full size
AMBIENT = 0.38                  # the light every surface gets; the rest comes from LIGHT by its angle
RES, SS = 2, 3                  # frames twice as fine as zoom 1 (sharp up close), drawn three times finer and averaged
GAMMA = 0.55                    # how much the greys are lifted (shade)

# Facings 1..8: east, south-east, south ... clockwise (y points south), as FigureSprites.direction picks them.
DIRECTIONS = [(math.cos(k * math.pi / 4), math.sin(k * math.pi / 4)) for k in range(8)]
RENDERED = (1, 2, 4, 5, 6)      # the rest are mirror images: south of east, north of west, north-east of south-west
MIRROR = {3: 1, 7: 5, 8: 4}

# pose -> (animation, phases): the player's figure (PlayerAvatar) takes one per frame.
POSES = {
    "stand": ("Bob/Bob_Idle", [0.0]),
    "walk": ("Bob/Bob_Walk", [k / 8 for k in range(8)]),
    "run": ("Bob/Bob_Run", [k / 8 for k in range(8)]),
    "sit": ("Bob/Bob_SatChair", [0.0]),
    "sitground": ("Bob/Bob_SitGround_Idle", [0.0]),
    "sneak": ("Bob/Bob_IdleSneak", [0.0]),
    "sneakwalk": ("Bob/Bob_WalkSneak", [k / 8 for k in range(8)]),
    "sneaklow": ("Bob/Bob_IdleLowSneak", [0.0]),
    "sneaklowwalk": ("Bob/Bob_WalkLowSneak", [k / 8 for k in range(8)]),
    "sneakrun": ("Bob/Bob_RunSneak", [k / 8 for k in range(8)]),
}
# Strides go round: a mirrored facing takes its twin's frame half a cycle on. Everything else is not a cycle.
CYCLIC = ("walk", "run", "sneakwalk", "sneaklowwalk", "sneakrun")
# A swing (design D14), by the game's own animation variable Weapon (AnimSets/player/melee, ranged: the set it picks),
# and a shove without a weapon: the swing raised, striking, gone through.
ATTACKS = {
    "1handed": ("Bob/Bob_Attack1Hand01_Hit", [0.125, 0.25, 0.375]),
    "knife": ("Bob/Bob_AttackKnife01_Hit", [0.125, 0.25, 0.375]),
    "2handed": ("Bob/Bob_AttackBat01_Hit", [0.125, 0.25, 0.3]),
    "spear": ("Bob/Bob_AttackSpear02_Hit", [0.125, 0.3, 0.5]),
    "heavy": ("Bob/Bob_Attack2H_Heavy01_Hit", [0.125, 0.25, 0.375]),
    "handgun": ("Bob/Bob_AttackHandgun", [0.0, 0.25, 0.5]),
    "firearm": ("Bob/Bob_AttackRifle", [0.0, 0.25, 0.5]),
    "shove": ("Bob/Bob_Shove", [0.25, 0.5, 0.625]),
    # at a zombie lying at the feet (design D17): the stomp (AnimSets/player/stomp/StompDefault: a shove when the
    # target lies close), and each kind's strike at the floor (melee/*/*OnFloor: the variable AimFloorAnim)
    "stomp": ("Bob/Bob_AttackFloorStamp", [0.2, 0.36, 0.55]),
    "floor1handed": ("Bob/Bob_AttackFloor1Hand", [0.2, 0.45, 0.65]),
    "floorknife": ("Bob/Bob_AttackFloorStab", [0.2, 0.45, 0.65]),
    "floor2handed": ("Bob/Bob_AttackFloorBat", [0.2, 0.45, 0.65]),
    "floorspear": ("Bob/Bob_AttackFloorSpear", [0.2, 0.45, 0.65]),
    "floorheavy": ("Bob/Bob_AttackFloor2H_Heavy", [0.2, 0.45, 0.65]),
}
for _name, _anim in ATTACKS.items():
    POSES["atk_" + _name] = _anim
# Strikes at the floor reach in front of the feet, further than the frame's room below them: their frames are taller.
REACHING = {"atk_" + name for name in ATTACKS if name.startswith("floor")}
REACHING_CANVAS = (260, 300)
# What is held (design D17): the shape of the item's own model, by class. Each class draws as one of the game's own
# weapons, carried by the right hand's prop bone. A model is classed by the first rule its folder and names match
# ("<folder>/<model> <mesh>"), else by its folder (WEAPON_FOLDERS); a model the mod does not know (another mod's) by
# the game's animation variable Weapon (WEAPON_OF).
WEAPONS = {
    "knife": "weapons/1handed/HuntingKnife", "small": "weapons/1handed/Screwdriver",
    "cleaver": "weapons/1handed/MeatCleaver", "machete": "weapons/1handed/Machete", "sword": "weapons/2handed/Katana",
    "handaxe": "weapons/1handed/HandAxe", "axe": "weapons/2handed/FireAxe", "pickaxe": "weapons/2handed/PickAxe",
    "hammer": "weapons/1handed/Hammer", "sledge": "weapons/2handed/SledgeHammer", "crowbar": "weapons/1handed/Crowbar",
    "pipe": "weapons/1handed/LeadPipe", "club": "weapons/1handed/ChairLeg", "bat": "weapons/2handed/Baseballbat",
    "plank": "weapons/2handed/Plank", "pan": "weapons/1handed/FryingPan", "shovel": "weapons/2handed/Shovel",
    "rake": "weapons/2handed/Rake", "pitchfork": "weapons/2handed/GardenFork", "spear": "weapons/2handed/SpearCrafted",
    "stick": "weapons/2handed/HockeyStick", "racket": "weapons/1handed/TennisRacket",
    "guitar": "weapons/2handed/Guitar_Acoustic", "umbrella": "weapons/2handed/Umbrella_Closed",
    "paddle": "weapons/2handed/CanoePadel", "throwable": "Molotov",
    "pistol": "weapons/firearm/M9_Pistol", "revolver": "weapons/firearm/Revolver",
    "shotgun": "weapons/firearm/PumpAction_Shotgun", "assault": "weapons/firearm/M16_Rifle",
    "rifle": "weapons/firearm/MSR788_Rifle",
}
WEAPON_RULES = [  # (class, the mesh's folder or None for any, a pattern of the model's and its mesh's names)
    ("pistol", "firearm", r"Handgun|Pistol|D_E|1911|NailGun|ToyGun"),
    ("revolver", "firearm", r"Revolver"),
    ("shotgun", "firearm", r"Shotgun|JS_2000|JS-3T"),
    ("assault", "firearm", r"AssaultRifle|M14|M16"),
    ("rifle", "firearm", r"Rifle|JS14|MSR|Carbine|Carabine|L92"),
    ("throwable", None, r"Bomb|Molotov|FlameTrap|NoiseMaker|Firecracker|[/ ]Stone_Hand|Flint_Stone"),
    ("spear", "2handed", r"Spear|Lance"),
    ("bat", None, r"[Bb]ase[Bb]all|Cudgel|2handed/Mace|TreeBranch_Spiked"),
    ("pitchfork", None, r"GardenFork(?!_ForkBroken|_HandleBroken)|ForkHead"),
    ("umbrella", None, r"Umbrella"),
    ("guitar", None, r"Guitar|Banjo|Keytar|Violin|Saxophone|Trumpet"),
    ("paddle", None, r"CanoePad|FishingRod|FishGaff"),
    ("racket", None, r"Racket"),
    ("stick", None, r"GolfClub|HockeyStick|PoolCue|LaCrosse"),
    ("sledge", None, r"Sledge|Maul|BarBell|Concrete|Bludgeon|MetalBlock_2Handed"),
    ("pan", None, r"FryingPan|SaucePan|Saucepan|GridlePan|Kettle"),
    ("pickaxe", None, r"(?<!Handle_)PickAxe(?!Handle)"),
    ("axe", "2handed", r"(?<!Pick)Axe|Apzxe|Morningstar"),
    ("handaxe", "1handed", r"(?<!Pick)Axe|Hatchet|Scythe|Saw_Flint|EntrenchingTool"),
    ("sword", None, r"Katana|Sword"),
    ("cleaver", None, r"Cleaver"),
    ("machete", None, r"Machete"),
    ("knife", None, r"Knife|Dagger|Shiv|Shank|Scalpel|LetterOpener|Bayonet|Bone_Sharp|Bottle|Glass|Fillet|Paring"
                    r"|Blade|Spear"),
    ("small", None, r"Screw[Dd]river|Pen|Pencil|(?<!Garden)Fork|Spoon|Scissors|IcePick|Chisel|Punch|Compass|File_|Railroad_Spike(?!Puller)"
                    r"|Stake|Drumstick|Flute|Recorder|Shears|Trowel|CanOpener"),
    ("hammer", None, r"Hammer|Mallet|Gavel"),
    ("crowbar", None, r"Crowbar|TireIron|Wrench|Poker|Snips|BoltCutters|SpikePuller|Hook|Ratchet"),
    ("pipe", None, r"Pipe|MetalBar|Steel_Rod|Nightstick|RidingCrop|Yardstick"),
    ("shovel", None, r"Shovel|Spade"),
    ("rake", None, r"Rake|Broom|Mop|Hoe|Plunger|Scythe"),
]
WEAPON_FOLDERS = {"firearm": "rifle", "2handed": "plank", "1handed": "club"}
WEAPON_OF = {"1handed": "pipe", "knife": "knife", "2handed": "bat", "heavy": "axe", "chainsaw": "axe",
             "spear": "spear", "handgun": "pistol", "firearm": "rifle", "throwing": "throwable"}
ATTACK_OF = {"1handed": "atk_1handed", "knife": "atk_knife", "2handed": "atk_2handed", "heavy": "atk_heavy",
             "chainsaw": "atk_heavy", "spear": "atk_spear", "handgun": "atk_handgun", "firearm": "atk_firearm",
             "throwing": "atk_1handed"}
FLOOR_OF = {"1handed": "atk_floor1handed", "knife": "atk_floorknife", "2handed": "atk_floor2handed",
            "spear": "atk_floorspear", "heavy": "atk_floorheavy"}
WEAPON_BONE = "Bip01_Prop1"

REGIONS = ("head", "torso", "upperarms", "forearms", "hands", "hips", "thighs", "calves", "feet")
# The body's layers: its regions, the limbs' left and right apart (a crop of both arms would be mostly empty).
PARTS = ("head", "torso", "hips", "upperarms_l", "upperarms_r", "forearms_l", "forearms_r", "hands_l", "hands_r",
         "thighs_l", "thighs_r", "calves_l", "calves_r", "feet_l", "feet_r")


def region_of(part):
    return part.split("_")[0]

# The game hides the body under clothes by mask parts (CharacterMask$Part, `m_Masks` in media/clothing/clothingItems):
# a region is hidden when every part covering it is (a vest hiding only the chest leaves the waist, so the torso).
MASK_PARTS = {0: ("head",), 1: ("chest", "waist"), 2: ("belt", "crotch"), 3: ("leftarm",), 4: ("lefthand",),
              5: ("rightarm",), 6: ("righthand",), 7: ("leftleg",), 8: ("leftfoot",), 9: ("rightleg",),
              10: ("rightfoot",), 11: ("belt", "crotch", "leftleg", "rightleg"), 12: ("chest",), 13: ("waist",),
              14: ("belt",), 15: ("crotch",)}
MASKED_BY = {"head": {"head"}, "torso": {"chest", "waist"}, "hips": {"belt", "crotch"},
             "upperarms_l": {"leftarm"}, "upperarms_r": {"rightarm"}, "forearms_l": {"leftarm"},
             "forearms_r": {"rightarm"}, "hands_l": {"lefthand"}, "hands_r": {"righthand"}, "thighs_l": {"leftleg"},
             "thighs_r": {"rightleg"}, "calves_l": {"leftleg"}, "calves_r": {"rightleg"}, "feet_l": {"leftfoot"},
             "feet_r": {"rightfoot"}}

# Classes of clothes that are meshes: id -> (male model, female model, masks, order back to front, all eight facings).
# A model "file:mesh" takes one mesh of a file holding several. Bags go behind the body when it faces the camera.
GARMENTS = {
    "trousers": ("Skinned/Clothes/Bob_Trousers:Bob_Trousers", "Skinned/Clothes/Kate_Trousers", (14, 15, 7, 9), 10),
    "shorts": ("Skinned/Clothes/Bob_LongShorts", "Skinned/Clothes/Kate_LongShorts", (14, 15), 10),
    "boilersuit": ("Skinned/Clothes/Bob_BoilerSuit", "Skinned/Clothes/Kate_BoilerSuit", (14, 15, 3, 5, 7, 9), 15),
    "sweater": ("Skinned/Clothes/Bob_Jumper", "Skinned/Clothes/Kate_Jumper", (12, 13, 14, 3, 5), 20),
    "hoodie": ("Skinned/Clothes/Bob_HoodieDOWN", "Skinned/Clothes/Kate_HoodieDown", (12, 13, 14, 3, 5), 20),
    "hoodieup": ("Skinned/Clothes/Bob_HoodieUP", "Skinned/Clothes/Kate_HoodieUP", (12, 13, 14, 3, 5), 20),
    "jacket": ("Skinned/Clothes/Bob_Jacket", "Skinned/Clothes/Kate_Jacket", (12, 13, 14, 3, 5), 30),
    "padded": ("Skinned/Clothes/Bob_JacketPadded", "Skinned/Clothes/Kate_JacketPadded", (12, 13, 14, 3, 5), 30),
    "longcoat": ("Skinned/Clothes/Bob_JacketLong", "Skinned/Clothes/Kate_JacketLong", (13, 14, 15, 3, 5), 30),
    "vest": ("Skinned/Clothes/Bob_HuntingVest", "Skinned/Clothes/Kate_HuntingVest", (12, 13), 40),
    "apron": ("Skinned/Clothes/Bob_Apron", "Skinned/Clothes/Kate_Apron", (), 45),
    "poncho": ("Skinned/Clothes/Bob_Poncho", "Skinned/Clothes/Kate_Poncho", (12, 13, 14, 15), 50),
    "backpack": ("Skinned/BackPacks/M_Schoolbag", "Skinned/BackPacks/F_Schoolbag", (), 60),
    "bigpack": ("Skinned/BackPacks/M_BigHikingBag", "Skinned/BackPacks/F_BigHikingBag", (), 60),
    "duffel": ("Skinned/BackPacks/M_DuffelBag", "Skinned/BackPacks/F_DuffelBag", (), 60),
    "satchel": ("Skinned/BackPacks/M_Satchel_New", "Skinned/BackPacks/F_Satchel_New", (), 60),
}
BAGS = ("backpack", "bigpack", "duffel", "satchel")
BAG_FRONT = 0.02  # a bag this much nearer the camera than the body, on average (tiles of depth), is in front of it
ONE_SIDED = ("duffel", "satchel")
# Hats sit on the head bone: id -> (male model, female model).
HATS = {
    "cap": ("Static/Clothes/M_BaseballCap", "Static/Clothes/F_BaseballCap"),
    "capreverse": ("Static/Clothes/M_BaseballCapReverse", "Static/Clothes/F_BaseballCapReverse"),
    "brimhat": ("Static/Clothes/M_CowboyHat", "Static/Clothes/F_CowboyHat"),
    "helmet": ("Static/Clothes/M_ArmyHelmet", "Static/Clothes/F_ArmyHelmet"),
    "fullhelmet": ("Static/Clothes/M_CrashHelmetFull", "Static/Clothes/F_CrashHelmetFull"),
    "beanie": ("Static/Clothes/M_ShowerCap", "Static/Clothes/F_ShowerCap"),
}
ORDER_HAIR, ORDER_BEARD, ORDER_HAT, ORDER_WEAPON, ORDER_BAG_BEHIND = 70, 75, 80, 85, 5

# Which class a clothing item's model belongs to, by words in the model's name (the first that matches).
HAT_WORDS = (("baseballcapreverse", "capreverse"),
             (("crashhelmet", "footballhelmet", "riothelmet", "metalhelmet", "sphhelmet", "boxingheadgear",
               "nbcmask", "spiffohead", "weldermask", "hatsack"), "fullhelmet"),
             (("mask", "glasses", "goggles", "earring", "nose", "eyepatch", "monocle", "wristwatch", "bracelet",
               "holster", "necklace", "choker", "headbandage", "thigh", "greave", "vambrace", "ring"), None),
             (("baseballcap", "policehat", "peakedcap", "capotain", "truckercap", "visor"), "cap"),
             (("cowboyhat", "bonniehat", "boonie", "summerhat", "stovepipe", "fedora", "tophat", "chefhat",
               "strawhat", "sunhat", "fishinghat", "bucket", "deerstalker", "hat_"), "brimhat"),
             ("helmet", "helmet"),
             (("beanie", "beret", "bandana", "sweatband", "showercap", "headband", "wooly", "woolly", "shemagh",
               "balaclava", "toque", "ushanka", "earmuff"), "beanie"))
GARMENT_WORDS = (("_rhand", None), ("_lhand", None),
                 ("duffel", "duffel"),
                 (("satchel", "sling", "leatherwaterbag", "canteen", "messenger"), "satchel"),
                 (("alice_pack", "bighiking", "hikingbag", "army_bag", "travel", "frame"), "bigpack"),
                 (("schoolbag", "hydration", "backpack", "knapsack", "riflecase", "guitar", "golfbag"), "backpack"),
                 (("fannypack", "fannypact", "holster", "tail", "kneepad", "elbowpad", "shinkneeguard", "greave",
                   "vambrace", "thigh", "shoulderpad", "shoulder_pad", "gloves", "scarf", "bob_tie", "bowtie",
                   "necklace", "choker", "gorget", "neckguard", "ammostrap", "bone_torso", "codpiece", "watch",
                   "bracelet", "earring", "glasses", "mask", "monocle", "eyepatch", "nose", "headbandage", "shemagh",
                   "football_pads", "shinpads", "articshoulder", "scba"), None),
                 ("hoodieup", "hoodieup"),
                 ("hoodie", "hoodie"),
                 (("boilersuit", "hazmat", "spiffosuit", "weddingdress", "overall", "coverall", "ghilliesuit"),
                  "boilersuit"),
                 (("shorts",), "shorts"),
                 (("trousers", "pants", "dungeree", "jeans", "leggings"), "trousers"),
                 (("jacketlong", "longcoat", "trench", "labcoat", "coatarmy", "robe", "weddingjacket", "judegsrobe"),
                  "longcoat"),
                 (("padded", "puffer", "parka", "sheepskin"), "padded"),
                 (("jumper", "sweater", "jersey", "shirt_icehockey", "shirt_football", "ghillietop", "cardigan"),
                  "sweater"),
                 (("huntingvest", "highvis", "bulletvest", "catchervest", "vest", "chestrig", "cuirass",
                   "alice_beltsus", "webbing"), "vest"),
                 ("apron", "apron"),
                 ("poncho", "poncho"),
                 (("jacket", "blazer", "varsity", "shellsuit", "coat"), "jacket"),
                 ("skirt", None))

# Hair styles by the shape they make at the echo's size: style name -> class, the first word that matches.
HAIR_WORDS = {
    False: ((("bald",), None), (("hatlong",), "m_hatlong"), (("hat",), "m_hat"),
            (("mohawk", "libertyspikes"), "m_mohawk"), (("ponytail", "braids", "mullet"), "m_ponytail"),
            (("fabian", "metal", "longbraids"), "m_long"),
            (("donny", "centrepartinglong", "buffont", "grungey"), "m_medium"), ((""), "m_short")),
    True: ((("bald",), None), (("hatlong",), "f_hatlong"), (("hat",), "f_hat"),
           (("mohawk", "libertyspikes"), "f_mohawk"), (("ponytail", "braids"), "f_ponytail"), (("bun",), "f_bun"),
           (("long", "kate"), "f_long"),
           (("bob", "overeye", "rachel", "back", "grungey", "buffont", "centrepartinglong", "overlefteye"), "f_bob"),
           ((""), "f_short")),
}
HAIRS = {
    "m_short": "Skinned/Hair/M_Hair_Short", "m_medium": "Skinned/Hair/Bob_Hair_Grungey",
    "m_long": "Skinned/Hair/Bob_Hair_Fabian", "m_ponytail": "Skinned/Hair/M_Hair_PonyTail",
    "m_mohawk": "Skinned/Hair/Bob_Hair_MohawkFan", "m_hat": "Skinned/Hair/M_Hair_ShortHat",
    "m_hatlong": "Skinned/Hair/Bob_Hair_HatLong",
    "f_short": "Skinned/Hair/F_Hair_Demi", "f_bob": "Skinned/Hair/F_Hair_Bob", "f_long": "Skinned/Hair/F_Hair_Long",
    "f_ponytail": "Skinned/Hair/F_Hair_PonyTail", "f_bun": "Skinned/Hair/F_Hair_Bun",
    "f_mohawk": "Skinned/Hair/Kate_Hair_MohawkFan", "f_hat": "Skinned/Hair/F_Hair_Hat",
    "f_hatlong": "Skinned/Hair/Kate_Hair_HatLong",
}
HAIR_TEXTURE = "F_Hair_White"


def norm_model(path):
    """A model path as clothing items and the game's ClothingItem.getModel give it, compared without case."""
    p = path.replace("\\", "/").lower().strip()
    for prefix in ("media/models_x/", "x:"):
        if p.startswith(prefix):
            p = p[len(prefix):]
    return p[:-2] if p.endswith(".x") else p


def norm_texture(path):
    return path.replace("\\", "/").strip()


def class_of_model(model, static):
    """The class a clothing model draws as, or None when it is too small to show at the echo's size."""
    name = norm_model(model).split("/")[-1]
    for words, cls in (HAT_WORDS if static else GARMENT_WORDS):
        if isinstance(words, str):
            words = (words,)
        if any(w in name for w in words):
            return cls
    return None


def hair_class(style, female):
    s = style.lower()
    for words, cls in HAIR_WORDS[female]:
        if isinstance(words, str):
            words = (words,)
        if any(w in s for w in words):
            return cls
    return None


def hidden_regions(masks):
    """The body's parts (PARTS) a clothing item's masks hide whole."""
    parts = set()
    for m in masks:
        parts.update(MASK_PARTS.get(int(m), ()))
    return frozenset(p for p in PARTS if MASKED_BY[p] <= parts)


def vertex_parts(mesh):
    """Each vertex's body part: its region (render_figure.REGIONS) and, for a limb, the side of the bone moving it."""
    best = [(0.0, "torso")] * len(mesh["vertices"])
    for sk in mesh["skins"]:
        region = next((r for key, r in rf.REGIONS if key in sk["bone"]), "torso")
        if region in ("upperarms", "forearms", "hands", "thighs", "calves", "feet"):
            region += "_l" if "_L_" in sk["bone"] else "_r"
        for vi, wt in zip(sk["indices"], sk["weights"]):
            if wt > best[vi][0]:
                best[vi] = (wt, region)
    return [r for _, r in best]


# The game's data ---------------------------------------------------------------------------------------------------

def read_clothing():
    items = {}
    for path in sorted(glob.glob(os.path.join(rf.MEDIA, "clothing", "clothingItems", "*.xml"))):
        text = open(path, encoding="utf-8", errors="replace").read()

        def tags(tag):
            return [v.strip() for v in re.findall(rf"<{tag}>([^<]*)</{tag}>", text)]

        name = os.path.basename(path)[:-4]
        items[name] = dict(male=norm_model((tags("m_MaleModel") or [""])[0]),
                           female=norm_model((tags("m_FemaleModel") or [""])[0]),
                           static=(tags("m_Static") or ["false"])[0] == "true",
                           textures=[norm_texture(t) for t in tags("textureChoices")],
                           base=[norm_texture(t) for t in tags("m_BaseTextures")],
                           hat=(tags("m_HatCategory") or [""])[0])
    return items


def script_blocks(text, keyword):
    """name -> body of every `keyword name { ... }` block in a script file."""
    out = {}
    for m in re.finditer(rf"^\s*{keyword}\s+(\S+)\s*\{{", text, re.M):
        depth, j = 1, m.end()
        while depth and j < len(text):
            depth += {"{": 1, "}": -1}.get(text[j], 0)
            j += 1
        out[m.group(1)] = text[m.end():j - 1]
    return out


def script_values(body):
    """The `Key = value,` lines of a block, keys as written, values without the comma."""
    return {m.group(1): m.group(2).strip() for m in re.finditer(r"^\s*(\w+)\s*=\s*([^\n]*?),?\s*$", body, re.M)}


def weapon_class(model, mesh):
    """The class a weapon model draws as (WEAPON_RULES, else its mesh's folder), or None for a model of no folder the
    rules know: "<folder>/<model> <mesh's name>" against each rule in turn."""
    parts = mesh.replace("\\", "/").split("/")
    folder = parts[1] if len(parts) > 2 and parts[0] == "weapons" else ""
    text = f"{folder}/{model} {parts[-1]}"
    for cls, where, pattern in WEAPON_RULES:
        if (where is None or where == folder) and re.search(pattern, text):
            return cls
    return WEAPON_FOLDERS.get(folder)


def weapon_kinds(values):
    """The values the game's Weapon variable can take for an item (WeaponType.getWeaponType [bytecode]): by its
    SwingAnim; a two-handed one is 1handed in one hand and 2handed (a spear: spear) in both; a gun a handgun in one."""
    swing = values.get("SwingAnim", "").lower()
    two = values.get("TwoHandWeapon", "").lower() == "true"
    if swing == "stab":
        return {"knife"}
    if swing == "heavy":
        return {"heavy"}
    if swing == "throw":
        return {"throwing"}
    if values.get("Ranged", "").lower() == "true":
        return {"firearm", "handgun"} if two else {"handgun"}
    return {"1handed"} | ({"spear" if swing == "spear" else "2handed"} if two else set())


_WEAPONS_READ = None


def read_weapons():
    """From the game's scripts: ({model name: class} for every weapon model and every model a weapon item names,
    {class: the Weapon values its items can take}). An item names its model by WeaponSprite or WeaponSpritesByIndex
    (one per variant: HandWeapon.getStaticModel returns the variant's)."""
    global _WEAPONS_READ
    if _WEAPONS_READ is None:
        scripts = os.path.join(rf.MEDIA, "scripts", "generated")
        meshes = {}
        for name in ("models_weapons.txt", "models_items.txt"):
            text = open(os.path.join(scripts, name), encoding="utf-8", errors="replace").read()
            for model, body in script_blocks(text, "model").items():
                mesh = re.search(r"^\s*mesh\s*=\s*([^,\n]+)", body, re.M)
                if mesh:
                    meshes.setdefault(model, mesh.group(1).strip())
        classes, kinds = {}, {}
        weapon_models = script_blocks(open(os.path.join(scripts, "models_weapons.txt"), encoding="utf-8",
                                           errors="replace").read(), "model")
        for model in weapon_models:
            cls = weapon_class(model, meshes.get(model, ""))
            if cls:
                classes[model] = cls
        items = script_blocks(open(os.path.join(scripts, "items", "weapon.txt"), encoding="utf-8",
                                   errors="replace").read(), "item")
        for values in map(script_values, items.values()):
            if values.get("ItemType") != "base:weapon":
                continue
            models = [m.strip() for m in (values.get("WeaponSpritesByIndex") or values.get("WeaponSprite") or "")
                      .split(";") if m.strip()]
            for model in models:
                cls = classes.get(model) or weapon_class(model, meshes.get(model, ""))
                if cls is None and values.get("SwingAnim", "").lower() in ("throw", "stone"):
                    cls = "throwable"
                if cls:
                    classes[model] = cls
                    kinds.setdefault(cls, set()).update(weapon_kinds(values))
        _WEAPONS_READ = (classes, kinds)
    return _WEAPONS_READ


def weapon_swings(cls, kinds):
    """The swings a class's layer is rendered in: its items' swings and strikes at the floor, the shove and the stomp
    (both draw with whatever is in hand)."""
    own = kinds.get(cls) or {kind for kind, c in WEAPON_OF.items() if c == cls}
    return ({ATTACK_OF[k] for k in own} | {FLOOR_OF[k] for k in own if k in FLOOR_OF}
            | {"atk_shove", "atk_stomp"})


def read_styles(file, sex):
    text = open(os.path.join(rf.MEDIA, "hairStyles", file), encoding="utf-8-sig").read()
    blocks = re.findall(rf"<{sex}>(.*?)</{sex}>", text, re.S)
    out = {}
    for b in blocks:
        name = re.search(r"<name>(.*?)</name>", b).group(1).strip()
        model = re.search(r"<model>(.*?)</model>", b)
        out[name] = dict(model=norm_model(model.group(1)) if model else "",
                         alternates=dict(re.findall(r'<alternate category="(\w+)" style="(\w+)"', b)))
    return out


_colours = {}


def texture_colour(rel):
    """The mean colour (0..1) of a texture's opaque pixels, or None when the game has no such loose file."""
    if rel not in _colours:
        path = os.path.join(rf.MEDIA, "textures", rel.replace("\\", "/") + ".png")
        if not os.path.exists(path):
            _colours[rel] = None
        else:
            w, h, rgba = rf.read_png(path)
            total = [0, 0, 0]
            count = 0
            for i in range(0, w * h * 4, 4 * 3):  # every third pixel is plenty for a mean
                if rgba[i + 3] > 128:
                    total[0] += rgba[i]
                    total[1] += rgba[i + 1]
                    total[2] += rgba[i + 2]
                    count += 1
            _colours[rel] = tuple(round(t / max(count, 1) / 255, 3) for t in total) if count else None
    return _colours[rel]


def luminance(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


_bodies = {}


def body_uv_regions(female):
    """(uv triangle, region) pairs of the body, for what a texture painted on it covers."""
    if female not in _bodies:
        body = rf.load("models_X/Skinned/{}.x".format("FemaleBody" if female else "MaleBody"))
        mesh = body["meshes"][0]
        regions = rf.vertex_regions(mesh)
        _bodies[female] = [((mesh["uvs"][a], mesh["uvs"][b], mesh["uvs"][c]), regions[a])
                           for a, b, c in mesh["triangles"]]
    return _bodies[female]


def painted_regions(rel, female):
    """The body regions a texture laid over the skin covers (at least half of each)."""
    path = os.path.join(rf.MEDIA, "textures", rel.replace("\\", "/") + ".png")
    if not os.path.exists(path):
        return ()
    tex = rf.Texture(path)
    area, covered = {}, {}
    for (p, q, r), region in body_uv_regions(female):
        a = abs((q[0] - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (q[1] - p[1])) / 2
        if a <= 0:
            continue
        hits = 0
        for wa, wb in ((1 / 3, 1 / 3), (0.6, 0.2), (0.2, 0.6), (0.2, 0.2)):
            u = p[0] + (q[0] - p[0]) * wa + (r[0] - p[0]) * wb
            v = p[1] + (q[1] - p[1]) * wa + (r[1] - p[1]) * wb
            hits += tex.brightness(u, v)[1] > 0.5
        area[region] = area.get(region, 0) + a
        covered[region] = covered.get(region, 0) + a * hits / 4
    return tuple(r for r in REGIONS if area.get(r) and covered.get(r, 0) / area[r] >= 0.5)


# Rendering ---------------------------------------------------------------------------------------------------------

class Frame:
    """One pose seen one way: the body's depth and regions, then any number of layers against it."""

    def __init__(self, female, anim, phase, facing, px=1, skin=None, canvas=CANVAS):
        """px: pixels per frame pixel (supersampling or a finer frame); skin: a texture shading the body (the face);
        canvas: the frame's size at zoom 1 (canvas_of), the feet at ANCHOR in it."""
        self.female = female
        self.facing = facing
        self.px = px
        body = rf.load("models_X/Skinned/{}.x".format("FemaleBody" if female else "MaleBody"))
        animation = rf.load(f"anims_X/{anim}.x")
        tracks = next(iter(animation["animations"].values()))
        last = max(v[-1][0] for keys in tracks.values() for v in keys.values() if v)
        self.t = phase % 1.0 * last
        self.tracks = tracks
        self.worlds = rf.bone_worlds(body, tracks, self.t)
        mesh = body["meshes"][0]
        standing = rf.skin(body, mesh, rf.bone_worlds(body, {}, 0))
        height = max(p[1] for p in standing) - min(p[1] for p in standing)
        self.scale = rf.HEIGHT_LEVELS * rf.TILES_PER_LEVEL / max(height, 1e-6)
        w, h = canvas[0] * px, canvas[1] * px
        self.w, self.h = w, h
        self.anchor = (ANCHOR[0] * px, ANCHOR[1] * px)
        self.depth = [1e9] * (w * h)
        self.region = [-1] * (w * h)
        self.gray = [0.0] * (w * h)
        self.posed = rf.skin(body, mesh, self.worlds)
        self.vregions = [PARTS.index(r) for r in vertex_parts(mesh)]
        self.triangles = mesh["triangles"]
        self._raster(self.posed, self.triangles, self.depth, self.gray, self.region, self.vregions,
                     skin, mesh["uvs"] if skin is not None else None)
        self._depths = {frozenset(): self.depth}

    def body_depth(self, hidden):
        """The body's depth without the regions `hidden` (a garment that hides them is drawn against the rest)."""
        if hidden not in self._depths:
            keep = [t for t in self.triangles if PARTS[self.vregions[t[0]]] not in hidden]
            depth = [1e9] * (self.w * self.h)
            self._raster(self.posed, keep, depth, [0.0] * (self.w * self.h), None, None)
            self._depths[hidden] = depth
        return self._depths[hidden]

    def _project(self, points):
        fx, fy = self.facing
        n = math.hypot(fx, fy) or 1
        fx, fy = fx / n, fy / n
        rx, ry = -fy, fx
        s = self.scale
        out = []
        for p in points:
            wx, wy, wh = (-p[2] * fx - p[0] * rx) * s, (-p[2] * fy - p[0] * ry) * s, p[1] * s
            k = self.px
            out.append((self.anchor[0] + (wx - wy) * 64 * k,
                        self.anchor[1] + ((wx + wy) * 32 - wh / rf.TILES_PER_LEVEL * 192) * k,
                        -0.612 * (wx + wy) - 0.5 * wh))
        return out, (fx, fy, rx, ry)

    def _raster(self, points, triangles, depth, gray, owner, owners, texture=None, uvs=None):
        """Draws triangles into depth/gray (and owner per pixel); returns the pixels it wrote."""
        if uvs is None:
            texture = None  # a mesh without texture coordinates: shading only
        proj, (fx, fy, rx, ry) = self._project(points)
        normals = rf.vertex_normals(points, triangles)
        lx, ly, lz = LIGHT
        lit = []
        for nv in normals:
            nx, ny, nz = -nv[2] * fx - nv[0] * rx, -nv[2] * fy - nv[0] * ry, nv[1]
            length = math.sqrt(nx * nx + ny * ny + nz * nz) or 1
            lit.append(AMBIENT + (1 - AMBIENT) * max(0.0, (nx * lx + ny * ly + nz * lz) / length))
        w, h = self.w, self.h
        written = set()
        for a, b, c in triangles:
            (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = proj[a], proj[b], proj[c]
            den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-9:
                continue
            minx, maxx = max(0, int(min(x0, x1, x2))), min(w - 1, int(max(x0, x1, x2)) + 1)
            miny, maxy = max(0, int(min(y0, y1, y2))), min(h - 1, int(max(y0, y1, y2)) + 1)
            la, lb, lc = lit[a], lit[b], lit[c]
            who = owners[a] if owners is not None else 0
            for py in range(miny, maxy + 1):
                cy = py + 0.5
                for px in range(minx, maxx + 1):
                    cx = px + 0.5
                    l0 = ((y1 - y2) * (cx - x2) + (x2 - x1) * (cy - y2)) / den
                    l1 = ((y2 - y0) * (cx - x2) + (x0 - x2) * (cy - y2)) / den
                    l2 = 1 - l0 - l1
                    if l0 < -1e-6 or l1 < -1e-6 or l2 < -1e-6:
                        continue
                    d = l0 * z0 + l1 * z1 + l2 * z2
                    k = py * w + px
                    if d >= depth[k]:
                        continue
                    detail = 1.0
                    if texture is not None:
                        u = l0 * uvs[a][0] + l1 * uvs[b][0] + l2 * uvs[c][0]
                        v = l0 * uvs[a][1] + l1 * uvs[b][1] + l2 * uvs[c][1]
                        g, alpha = texture.brightness(u, v)
                        if alpha < 0.5:
                            continue
                        detail = texture.detail(g)
                    depth[k] = d
                    gray[k] = (l0 * la + l1 * lb + l2 * lc) * detail
                    if owner is not None:
                        owner[k] = who
                    written.add(k)
        return written

    def layer(self, model_rel, texture=None, bone=None, hidden=frozenset()):
        """A mesh (clothes, a bag, hair, a beard; or a bone's static model) against the body without the regions it
        hides: its own pixels' grey."""
        file, _, mesh_name = model_rel.partition(":")
        model = rf.load("models_X/" + file + ".x")
        pieces = [m for m in model["meshes"] if not mesh_name or m["name"] == mesh_name]
        depth = list(self.body_depth(hidden))
        gray = [0.0] * (self.w * self.h)
        written = set()
        if bone is not None:
            m = self.worlds[bone]
            for piece in pieces:
                points = [[x * m[0] + y * m[4] + z * m[8] + m[12], x * m[1] + y * m[5] + z * m[9] + m[13],
                           x * m[2] + y * m[6] + z * m[10] + m[14]] for x, y, z in piece["vertices"]]
                written |= self._raster(points, piece["triangles"], depth, gray, None, None, texture, piece["uvs"])
        else:
            worlds = rf.bone_worlds(model, self.tracks, self.t)
            for piece in pieces:
                points = rf.skin(model, piece, worlds)
                written |= self._raster(points, piece["triangles"], depth, gray, None, None, texture, piece["uvs"])
        return {k: gray[k] for k in written}

    def mean_depth(self, model_rel):
        """How far from the camera a mesh lies on average along the ground, posed (None: the body); its height is left
        out, or anything high (a bag on the back) would count as near."""
        if model_rel is None:
            points = self.posed
        else:
            file, _, mesh_name = model_rel.partition(":")
            model = rf.load("models_X/" + file + ".x")
            worlds = rf.bone_worlds(model, self.tracks, self.t)
            points = []
            for piece in model["meshes"]:
                if not mesh_name or piece["name"] == mesh_name:
                    points += rf.skin(model, piece, worlds)
        _, (fx, fy, rx, ry) = self._project([])
        total = 0.0
        for p in points:
            total += -0.612 * ((-p[2] * fx - p[0] * rx) + (-p[2] * fy - p[0] * ry)) * self.scale
        return total / max(len(points), 1)

    def regions(self):
        """The body's own pixels by part: index in PARTS -> {pixel: grey}."""
        out = {}
        for k, r in enumerate(self.region):
            if r >= 0:
                out.setdefault(r, {})[k] = self.gray[k]
        return out


class Detail(rf.Texture):
    """A texture whose brightness only shades a layer around its own average (seams, folds), softened."""

    def __init__(self, path, tint=None):
        super().__init__(path, tint)
        total = count = 0
        for i in range(self.w * self.h):
            if self.rgba[i * 4 + 3] > 128:
                r, g, b = self.rgba[i * 4:i * 4 + 3]
                total += 0.299 * r + 0.587 * g + 0.114 * b
                count += 1
        self.mean = max(total / max(count, 1) / 255, 0.05)

    def detail(self, g):
        return max(0.5, min(1.6, (g / self.mean) ** 0.6))


class Plain:
    """No texture: every pixel counts, shading only."""

    def brightness(self, u, v):
        return 1.0, 1.0

    def detail(self, g):
        return 1.0


def shade(g):
    """A layer's stored grey for lighting g (AMBIENT..1): the figure's gamma lift, before the tone multiplies it."""
    return 0.12 + 0.88 * max(0.0, min(1.0, g)) ** GAMMA


def tone_of(albedo):
    """What multiplies a layer for something of this albedo (0..1): lifted, so dark clothes still read on black.
    LookData's tones are albedos; PlayerLook.tone does the same lift in Lua."""
    return 0.2 + 0.8 * max(0.0, min(1.0, albedo)) ** 0.55


def dilate(pixels, w, h, radius):
    """Pixels within `radius` of any of `pixels`."""
    disk = [(dx, dy) for dx in range(-radius, radius + 1) for dy in range(-radius, radius + 1)
            if dx * dx + dy * dy <= radius * radius + radius]
    out = set()
    for k in pixels:
        x, y = k % w, k // w
        for dx, dy in disk:
            xx, yy = x + dx, y + dy
            if 0 <= xx < w and 0 <= yy < h:
                out.add(yy * w + xx)
    return out


def texture_path(rel):
    return os.path.join(rf.MEDIA, "textures", rel.replace("\\", "/") + ".png")


# What gets rendered --------------------------------------------------------------------------------------------------

def detail_texture(rel):
    path = texture_path(rel) if rel else None
    return Detail(path) if path and os.path.exists(path) else Plain()


def representative_textures(items):
    """For each class and sex, the first texture of the first item drawn as its very model (its folds and seams)."""
    out = {}
    for name in sorted(items):
        it = items[name]
        for female in (False, True):
            model = it["female" if female else "male"] or it["male"]
            if not model or not it["textures"]:
                continue
            for cls, spec in list(GARMENTS.items()) + list(HATS.items()):
                own = spec[1 if female else 0].split(":")[0]
                if norm_model(own) == model and (cls, female) not in out and os.path.exists(texture_path(
                        it["textures"][0])):
                    out[(cls, female)] = it["textures"][0]
    return out


def layer_specs(items, beards):
    """Every layer: id -> dict(female, model, texture, bone, hidden, dirs[, skip: poses it has no frames in])."""
    reps = representative_textures(items)
    specs = {}
    for female in (False, True):
        sex = "f" if female else "m"
        for cls, (male, fem, masks, _order) in GARMENTS.items():
            specs[f"{sex}_{cls}"] = dict(female=female, model=fem if female else male,
                                         texture=reps.get((cls, female)), bone=None,
                                         hidden=hidden_regions(masks),
                                         dirs=tuple(range(1, 9)) if cls in ONE_SIDED else RENDERED)
        for cls, (male, fem) in HATS.items():
            model = fem if female and os.path.exists(os.path.join(rf.MEDIA, "models_X", fem + ".x")) else male
            specs[f"{sex}_{cls}"] = dict(female=female, model=model, texture=reps.get((cls, female)),
                                         bone="Bip01_Head", hidden=frozenset(), dirs=RENDERED)
        kinds = read_weapons()[1]
        for cls, model in WEAPONS.items():
            # shading only: a weapon's texture is laid out for its own mesh, and any of it would do. In the right
            # hand, so in all eight facings (a mirror image would hold it in the left); of the swings, only its own
            # (weapon_swings)
            swings = weapon_swings(cls, kinds)
            specs[f"{sex}_weapon_{cls}"] = dict(female=female, model=model, texture=None, bone=WEAPON_BONE,
                                                hidden=frozenset(), dirs=tuple(range(1, 9)),
                                                skip=frozenset(p for p in POSES
                                                               if p.startswith("atk_") and p not in swings))
    for cls, model in HAIRS.items():
        specs[cls] = dict(female=cls.startswith("f_"), model=model, texture=HAIR_TEXTURE, bone=None,
                          hidden=frozenset(), dirs=RENDERED)
    for style, model in beards.items():
        specs["beard_" + style.lower()] = dict(female=False, model=model, texture=HAIR_TEXTURE, bone=None,
                                              hidden=frozenset(), dirs=RENDERED)
    return specs


def smooth(pixels, w, ss):
    """A layer's pixels drawn ss times finer (w: that width) -> {k: (grey, coverage)} at the frame's own pixels."""
    ow = w // ss
    acc = {}
    for k, g in pixels.items():
        i = (k // w // ss) * ow + (k % w) // ss
        a = acc.get(i)
        if a is None:
            acc[i] = [g, 1]
        else:
            a[0] += g
            a[1] += 1
    n = ss * ss
    return {i: (a[0] / a[1], a[1] / n) for i, a in acc.items()}


def smooth_parts(regions, w, ss):
    """The body's parts drawn ss times finer -> {part index: {k: (grey, coverage)}}: each pixel goes whole to the part
    covering most of it, with the whole body's coverage, so the body's outline is smooth and its parts meet seamlessly."""
    ow = w // ss
    acc = {}
    for part, pixels in regions.items():
        for k, g in pixels.items():
            i = (k // w // ss) * ow + (k % w) // ss
            cell = acc.setdefault(i, {})
            a = cell.get(part)
            if a is None:
                cell[part] = [g, 1]
            else:
                a[0] += g
                a[1] += 1
    n = ss * ss
    out = {}
    for i, cell in acc.items():
        part, (total, count) = max(cell.items(), key=lambda item: item[1][1])
        out.setdefault(part, {})[i] = (total / count, sum(a[1] for a in cell.values()) / n)
    return out


def crop(fill, w):
    """fill {k: (grey, coverage)} -> (x0, y0, cw, ch, rgba): the grey lifted (shade), the coverage as alpha; or None."""
    if not fill:
        return None
    xs = [k % w for k in fill]
    ys = [k // w for k in fill]
    x0, y0, x1, y1 = min(xs), min(ys), max(xs) + 1, max(ys) + 1
    cw, ch = x1 - x0, y1 - y0
    rgba = bytearray(cw * ch * 4)
    for k, (g, coverage) in fill.items():
        i = ((k // w - y0) * cw + (k % w - x0)) * 4
        v = int(255 * shade(g))
        rgba[i:i + 4] = bytes((v, v, v, min(255, int(255 * coverage + 0.5))))
    return x0, y0, cw, ch, bytes(rgba)


def halo_crop(fill, w, h):
    """The halo (what the layer covers at least half of, grown by the outline and its gap), white, at half size:
    (x0, y0, cw, ch, rgba) with x0, y0 at full size and even, or None."""
    inside = {k for k, (_, coverage) in fill.items() if coverage >= 0.5}
    if not inside:
        return None
    grown = dilate(inside, w, h, (OUTLINE + GAP) * RES)
    xs = [k % w for k in grown]
    ys = [k // w for k in grown]
    x0, y0 = min(xs) // 2 * 2, min(ys) // 2 * 2
    x1, y1 = max(xs) + 1, max(ys) + 1
    cw, ch = (x1 - x0 + 1) // 2, (y1 - y0 + 1) // 2
    counts = [0] * (cw * ch)
    for k in grown:
        counts[((k // w - y0) // 2) * cw + (k % w - x0) // 2] += 1
    rgba = bytearray(cw * ch * 4)
    for i, n in enumerate(counts):
        if n:
            rgba[i * 4:i * 4 + 4] = bytes((255, 255, 255, min(255, n * 64)))
    return x0, y0, cw, ch, bytes(rgba)


def skin_detail(female):
    """The skin's own shading (the face's eyes, brows and mouth, the hands' knuckles), as a texture's detail."""
    return Detail(texture_path("Body/FemaleBody01" if female else "Body/MaleBody01"))


def canvas_of(pose):
    """The frame's size at zoom 1 for a pose: strikes at the floor reach further below the feet (REACHING)."""
    return REACHING_CANVAS if pose in REACHING else CANVAS


def render_job(job):
    """Renders every layer of one sex in one pose, phase and facing, smoothed down to the frames' own pixels."""
    female, pose, k, direction, specs = job
    anim, phases = POSES[pose]
    frame = Frame(female, anim, phases[k - 1], DIRECTIONS[direction - 1], px=RES * SS, skin=skin_detail(female),
                  canvas=canvas_of(pose))
    fine = frame.w
    w, h = frame.w // SS, frame.h // SS
    out = {}
    sex = "f" if female else "m"
    if direction in pose_dirs(pose, RENDERED):
        parts = smooth_parts(frame.regions(), fine, SS)
        for r, name in enumerate(PARTS):
            # each part its own halo: a part hidden under clothes may stick out of them, and must not be outlined
            fill = parts.get(r, {})
            out[f"{sex}_body_{name}"] = (crop(fill, w), halo_crop(fill, w, h))
    for lid, spec in specs.items():
        if spec["female"] != female or direction not in pose_dirs(pose, spec["dirs"]):
            continue
        texture = detail_texture(spec["texture"])
        fill = smooth(frame.layer(spec["model"], texture, spec["bone"], spec["hidden"]), fine, SS)
        out[lid] = (crop(fill, w), halo_crop(fill, w, h))
    return (female, pose, k, direction), out


# Packing and writing ---------------------------------------------------------------------------------------------

MAX_TEXTURE = (4096, 2048)  # no texture bigger: frames that need more fill several, each as full as it goes


def texture_sizes(limit):
    """The power-of-two texture sizes up to limit, the smallest first (of two the same size, the wider)."""
    sizes = [(64 << i, 64 << j) for i in range(8) for j in range(8)
             if 64 << i <= limit[0] and 64 << j <= limit[1]]
    return sorted(sizes, key=lambda s: (s[0] * s[1], -s[0]))


def shelve(pieces, width, height, partial=False):
    """Packs [(w, h)] tallest first onto shelves across width x height, each piece on the first shelf with room left:
    the places, or None if they do not fit (partial: the pieces that do not fit get None, the rest still go in).
    Pieces stay a pixel apart and off the right and bottom edges, as a texture loaded without flag 32 wraps round
    (GL_REPEAT [bytecode]) and its smoothing would pull in the far side."""
    places = [None] * len(pieces)
    shelves = []  # [top, the width taken]
    top = 0
    for i in sorted(range(len(pieces)), key=lambda i: (-pieces[i][1], -pieces[i][0])):
        w, h = pieces[i]
        if w == 0:
            places[i] = (0, 0)
            continue
        for shelf in shelves:
            if shelf[1] + w + 1 <= width:
                places[i] = (shelf[1], shelf[0])
                shelf[1] += w + 1
                break
        else:
            if w + 1 > width or top + h + 1 > height:
                if partial:
                    continue
                return None
            places[i] = (0, top)
            shelves.append([top, w + 1])
            top += h + 1
    return places


def pack(pieces, limit=None):
    """[(w, h)] packed into the smallest power-of-two texture up to limit (MAX_TEXTURE) they fit in: (places, width,
    height), or None if none does."""
    area = sum((w + 1) * (h + 1) for w, h in pieces if w)
    for width, height in texture_sizes(limit or MAX_TEXTURE):
        if width * height >= area:
            places = shelve(pieces, width, height)
            if places is not None:
                return places, width, height
    return None


def fill_textures(pieces):
    """[(w, h)] over as few textures as hold them: MAX_TEXTURE ones, each as full as it goes, then the smallest power
    of two the rest fit in: [(width, height, {piece index: place})]."""
    out = []
    rest = list(range(len(pieces)))
    while rest:
        sizes = [pieces[i] for i in rest]
        packed = pack(sizes)
        if packed is not None:
            places, width, height = packed
            out.append((width, height, dict(zip(rest, places))))
            break
        placed = {i: p for i, p in zip(rest, shelve(sizes, *MAX_TEXTURE, partial=True)) if p is not None}
        if not placed:
            raise SystemExit(f"a frame of {sizes[0][0]}x{sizes[0][1]} does not fit in {MAX_TEXTURE[0]}x{MAX_TEXTURE[1]}")
        out.append((MAX_TEXTURE[0], MAX_TEXTURE[1], placed))
        rest = [i for i in rest if i not in placed]
    return out


def pose_dirs(pose, dirs):
    """The facings a layer has frames for in a pose: a stride the layer's own (five, the rest mirrored half a stride
    on, or eight); anything else all eight, as its mirror image would be another pose: the other knee down (crouched
    on one knee, sitting), the swing with the other hand (design D14), and the figure would change as it turned."""
    return dirs if pose in CYCLIC else tuple(range(1, 9))


def frame_keys(dirs):
    return [(pose, d, k) for pose, (_, phases) in POSES.items() for d in pose_dirs(pose, dirs)
            for k in range(1, len(phases) + 1)]


def frames_key(specs):
    """What the rendered frames are of: the poses, the resolution and every layer as specified (its model, texture,
    facings, the poses it skips...). Frames cached under another key are rendered again; a change to the rendering
    itself is not seen, so drop the cache then."""
    def canon(value):
        return tuple(sorted(value)) if isinstance(value, (set, frozenset)) else value
    layers = sorted((lid, sorted((k, canon(v)) for k, v in s.items())) for lid, s in specs.items())
    return hashlib.sha1(repr((RES, SS, list(POSES.items()), CYCLIC, layers)).encode()).hexdigest()


def main_generate(processes, cache=None):
    items = read_clothing()
    beard_styles = read_beards()
    beards = {name: s for name, s in beard_styles.items()}
    specs = layer_specs(items, {name: s["model"] for name, s in beards.items()})
    key = frames_key(specs)
    if cache and os.path.exists(cache):
        with open(cache, "rb") as f:
            cached = pickle.loads(zlib.decompress(f.read()))
        if isinstance(cached, dict) and cached.get("key") == key:
            print(f"{len(cached['results'])} rendered frames from {cache}", flush=True)
            write_all(cached["results"], specs, items, beards)
            return
        print(f"{cache} holds frames of other layers or poses: rendering again", flush=True)
    jobs = []
    for female in (False, True):
        for pose, (_, phases) in POSES.items():
            for k in range(1, len(phases) + 1):
                for d in range(1, 9):
                    sex_specs = {lid: s for lid, s in specs.items()
                                 if s["female"] == female and d in pose_dirs(pose, s["dirs"])
                                 and pose not in s.get("skip", ())}
                    if d in pose_dirs(pose, RENDERED) or sex_specs:
                        jobs.append((female, pose, k, d, sex_specs))
    print(f"{len(specs)} layers, {len(jobs)} frames to render", flush=True)
    results = {}
    with multiprocessing.Pool(processes) as pool:
        for n, (key, out) in enumerate(pool.imap_unordered(render_job, jobs, chunksize=2), start=1):
            results[key] = out
            if n % 50 == 0 or n == len(jobs):
                print(f"{n}/{len(jobs)}", flush=True)
    if cache:
        with open(cache, "wb") as f:
            f.write(zlib.compress(pickle.dumps({"key": key, "results": results}, pickle.HIGHEST_PROTOCOL), 1))
    write_all(results, specs, items, beards)


def read_beards():
    text = open(os.path.join(rf.MEDIA, "hairStyles", "beardStyles.xml"), encoding="utf-8-sig").read()
    out = {}
    for b in re.findall(r"<style>(.*?)</style>", text, re.S):
        name = re.search(r"<name>(.*?)</name>", b).group(1).strip()
        model = re.search(r"<model>(.*?)</model>", b)
        if model and model.group(1).strip():
            out[name] = dict(model=model_rel(norm_model(model.group(1))))
    return out


def model_rel(norm):
    """A normalised model path as a path under models_X with the case the files have (macOS does not care, but the
    paths in the generated data read better)."""
    parts = norm.split("/")
    folder = os.path.join(rf.MEDIA, "models_X")
    out = []
    for part in parts:
        names = {n.lower(): n for n in os.listdir(folder)} if os.path.isdir(folder) else {}
        name = names.get(part.lower()) or names.get(part.lower() + ".x")
        if name is None:
            out.append(part)
            folder = os.path.join(folder, part)
            continue
        out.append(name[:-2] if name.lower().endswith(".x") else name)
        folder = os.path.join(folder, name)
    return "/".join(out)


def layer_pieces(lid, dirs, results):
    """A layer's pieces in the order the mod reads its frames: [(lid, key, "fill" | "halo", crop)]."""
    female = lid.startswith("f_")
    out = []
    for key in frame_keys(dirs):
        fill, halo = results[(female, key[0], key[2], key[1])].get(lid, (None, None))
        for part, crop_ in (("fill", fill), ("halo", halo)):
            if crop_ is not None:
                out.append((lid, key, part, crop_))
    return out


def write_all(results, specs, items, beards):
    os.makedirs(LOOK_DIR, exist_ok=True)
    for old in glob.glob(os.path.join(LOOK_DIR, "*.png")):
        os.remove(old)
    # textures: a layer's own, or as few as hold its frames; the body's parts, always drawn together, share theirs
    groups = {}
    for sex in ("m", "f"):
        groups[f"{sex}_body"] = [f"{sex}_body_{r}" for r in PARTS]
    for lid in specs:
        groups[lid] = [lid]
    dirs_of = {lid: s["dirs"] for lid, s in specs.items()}
    for sex in ("m", "f"):
        for r in PARTS:
            dirs_of[f"{sex}_body_{r}"] = RENDERED
    anchor = (ANCHOR[0] * RES, ANCHOR[1] * RES)
    textures_lua, layers_lua = {}, {}
    total_bytes = 0
    for group, ids in groups.items():
        owners = [p for lid in ids for p in layer_pieces(lid, dirs_of[lid], results)]
        filled = fill_textures([(c[2], c[3]) for *_, c in owners])
        placed = {}
        for n, (width, height, places) in enumerate(filled):
            texture = group if len(filled) == 1 else f"{group}_{chr(ord('a') + n)}"
            atlas = bytearray(width * height * 4)
            for i, (px, py) in places.items():
                lid, key, part, (x0, y0, cw, ch, rgba) = owners[i]
                for row in range(ch):
                    start = ((py + row) * width + px) * 4
                    atlas[start:start + cw * 4] = rgba[row * cw * 4:(row + 1) * cw * 4]
                placed[(lid, key, part)] = (texture, px, py, cw, ch, anchor[0] - x0, anchor[1] - y0)
            path = os.path.join(LOOK_DIR, texture + ".png")
            rf.write_png(path, width, height, atlas)
            total_bytes += os.path.getsize(path)
            textures_lua[texture] = (width, height)
            print(f"{texture}: {width}x{height}, {os.path.getsize(path) // 1024} KB", flush=True)
        for lid in ids:
            used, frames = [], []
            for key in frame_keys(dirs_of[lid]):
                numbers = []
                for part in ("fill", "halo"):
                    p = placed.get((lid, key, part))
                    if p is None:
                        numbers += [0] * 7
                        continue
                    if p[0] not in used:
                        used.append(p[0])
                    numbers += [used.index(p[0]) + 1, *p[1:]]
                frames.append(",".join(str(v) for v in numbers))
            layers_lua[lid] = (used, len(dirs_of[lid]), ";".join(frames))
    write_frames_lua(textures_lua, layers_lua)
    write_data_lua(specs, items, beards)
    print(f"{len(layers_lua)} layers in {len(textures_lua)} textures, {total_bytes // 1024} KB -> {LOOK_DIR}; "
          f"{FRAMES_LUA}; {DATA_LUA}")


def write_frames_lua(textures_lua, layers_lua):
    lines = ["-- Generated by tools/gen_looks.py from the installed game's own models and animations: do not edit.",
             "-- The layers of the player's own look (design D11): the body by part (*_body_*), clothes by class, hats,",
             "-- bags, hair, beards and the weapon in hand (D14). `textures`: each texture's path and size. Each layer:",
             "-- the textures its frames are in, how many facings it was rendered in (5: east, south-east, south-west,",
             "-- west, north-west, a stride's other three mirrored half a stride on, while poses held still and swings",
             "-- have all eight; 8: all), and its frames, pose by pose (`poses`: name, frames, whether it is a stride),",
             "-- facing by facing, frame by frame: the fill (which of the layer's textures, its place and size there,",
             "-- where the feet are in it), then the halo (the same; its size at half, its feet at full size), all in",
             f"-- pixels {RES} times as fine as zoom 1 with 2x tiles ({192 * RES} a level), smoothed (design D12).",
             "-- 0 where the layer shows nothing.",
             "return {",
             f"    levelPx = {192 * RES},",
             "    poses = { " + ", ".join(f'{{ "{p}", {len(ph)}, {"true" if p in CYCLIC else "false"} }}'
                                       for p, (_, ph) in POSES.items()) + " },",
             "    textures = {"]
    for name in sorted(textures_lua):
        width, height = textures_lua[name]
        lines.append(f'        {name} = {{ "{TEXTURE_PREFIX}{name}.png", {width}, {height} }},')
    lines += ["    },", "    layers = {"]
    for lid in sorted(layers_lua):
        used, dirs, frames = layers_lua[lid]
        lines.append(f'        {lid} = {{ {{ {", ".join(chr(34) + t + chr(34) for t in used)} }}, {dirs},')
        lines.append(f'            "{frames}" }},')
    lines += ["    },", "}", ""]
    with open(FRAMES_LUA, "w") as out:
        out.write("\n".join(lines))


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_colour(c):
    return "{ " + ", ".join(f"{v:.3f}".rstrip("0").rstrip(".") if v else "0" for v in c) + " }"


def bag_front(spec):
    """The facings (1..8) in which a bag, the character standing, hangs in front of the body: its mesh lies, on
    average, nearer the camera than the body's (its straps over the chest do not count)."""
    front = []
    for d in range(1, 9):
        frame = Frame(spec["female"], POSES["stand"][0], 0.0, DIRECTIONS[d - 1])
        if frame.mean_depth(spec["model"]) < frame.mean_depth(None) - BAG_FRONT:
            front.append(d)
    return front


def write_data_lua(specs, items, beards):
    """What PlayerLook needs to choose layers and tones: skins, hair, beards, classes, items and models."""
    lines = ["-- Generated by tools/gen_looks.py from the installed game's clothing, hair and skin files: do not edit.",
             "-- What PlayerLook needs to put the player's own look together from the layers in LookFrames (design D11).",
             "return {"]
    # skins
    skins = {}
    for sex, prefix in (("male", "MaleBody0"), ("female", "FemaleBody0")):
        tones = []
        for i in range(1, 6):
            c = texture_colour(f"Body/{prefix}{i}")
            tones.append(round(luminance(c), 3) if c else 0.6)
        skins[sex] = tones
    lines.append("    -- the skin's albedo by the skin texture's index + 1")
    lines.append("    skins = { male = { " + ", ".join(map(str, skins["male"])) + " }, female = { "
                 + ", ".join(map(str, skins["female"])) + " } },")
    hair_white = texture_colour(HAIR_TEXTURE) or (0.8, 0.8, 0.8)
    lines.append("    -- the body's layers (<sex>_body_<part>), back to front does not matter: they do not overlap; a part's")
    lines.append("    -- region is its name up to the first _")
    lines.append("    parts = { " + ", ".join(lua_str(p) for p in PARTS) + " },")
    lines.append("    -- hair and beards are this texture tinted by the character's hair or beard colour")
    lines.append("    hairTexture = " + lua_colour(hair_white) + ",")
    # classes
    lines.append("    -- what draws as a mesh: the order back to front and the body parts it hides; a bag goes behind the")
    lines.append("    -- body (order.bagBehind) except in the facings where it hangs in front of it (frontm, frontf: men, women)")
    lines.append("    classes = {")
    for cls, (_m, _f, masks, order) in GARMENTS.items():
        hid = " ".join(p for p in PARTS if p in hidden_regions(masks))
        bag = ""
        if cls in BAGS:
            bag = ", bag = true" + "".join(f', front{sex} = "{" ".join(map(str, bag_front(specs[sex + "_" + cls])))}"'
                                           for sex in ("m", "f"))
        lines.append(f'        {cls} = {{ order = {order}, hides = "{hid}"{bag} }},')
    for cls in HATS:
        lines.append(f'        {cls} = {{ order = {ORDER_HAT}, hides = "", hat = true }},')
    lines.append("    },")
    lines.append(f"    order = {{ hair = {ORDER_HAIR}, beard = {ORDER_BEARD}, weapon = {ORDER_WEAPON}, "
                 f"bagBehind = {ORDER_BAG_BEHIND} }},")
    lines.append("    -- what is held: the class of the item's own model (weaponModels, lower case: design D17), else by the")
    lines.append("    -- game's own animation variable Weapon (weapons); how it swings by that variable (design D14), and at a")
    lines.append("    -- zombie lying at the feet (floors: the variable AimFloorAnim; a shove there is the stomp); a swing")
    lines.append("    -- without one is a shove")
    lines.append("    weapons = { " + ", ".join(f"[{lua_str(k)}] = {lua_str(v)}" for k, v in WEAPON_OF.items()) + " },")
    lines.append("    attacks = { " + ", ".join(f"[{lua_str(k)}] = {lua_str(v)}" for k, v in ATTACK_OF.items())
                 + ', shove = "atk_shove", stomp = "atk_stomp" },')
    lines.append("    floors = { " + ", ".join(f"[{lua_str(k)}] = {lua_str(v)}" for k, v in FLOOR_OF.items()) + " },")
    lines.append("    weaponModels = {")
    by_lower = {}
    for model, cls in sorted(read_weapons()[0].items()):
        by_lower.setdefault(model.lower(), cls)
    for model, cls in sorted(by_lower.items()):
        lines.append(f"        [{lua_str(model)}] = {lua_str(cls)},")
    lines.append("    },")
    # hair
    lines.append("    -- hair: style (lower case: the game compares them so) -> { layer (false: none), the style worn under a")
    lines.append("    -- hat of each category }")
    lines.append("    hair = {")
    for female, sex in ((False, "male"), (True, "female")):
        styles = read_styles("hairStyles.xml", sex)
        lines.append(f"        {sex} = {{")
        for name in sorted(styles):
            cls = hair_class(name, female)
            alts = ", ".join(f"{k} = {lua_str(v.lower())}" for k, v in sorted(styles[name]["alternates"].items()))
            lines.append(f"            [{lua_str(name.lower())}] = {{ {lua_str(cls) if cls else 'false'}, {{ {alts} }} }},")
        lines.append("        },")
    lines.append("    },")
    lines.append("    beards = { " + ", ".join(f"[{lua_str(n.lower())}] = {lua_str('beard_' + n.lower())}"
                                         for n in sorted(beards)) + " },")
    # items
    lines.append("    -- clothing items by name: c = class (a mesh), p = regions painted (a texture on the body; pf for")
    lines.append("    -- women when theirs differ), t = colour of each texture choice, b = of each base texture,")
    lines.append("    -- h = hat category (decides the hair under it: nohair, nohairnobeard or a style's alternate; nobeard,")
    lines.append("    -- a mask, hides the beard only)")
    lines.append("    items = {")
    for name in sorted(items):
        it = items[name]
        fields = []
        model = it["male"] or it["female"]
        cls = class_of_model(model, it["static"]) if model else None
        if cls:
            fields.append(f"c = {lua_str(cls)}")
        if not model and it["base"]:
            regions_m = painted_regions(it["base"][0], False)
            regions_f = painted_regions(it["base"][0], True)
            if regions_m or regions_f:
                fields.append(f"p = {lua_str(' '.join(regions_m))}")
                if regions_f != regions_m:
                    fields.append(f"pf = {lua_str(' '.join(regions_f))}")
        if it["hat"]:
            fields.append(f"h = {lua_str(it['hat'])}")
        if cls and it["textures"]:
            cols = [texture_colour(t) for t in it["textures"]]
            fields.append("t = { " + ", ".join(lua_colour(c or (0.45, 0.45, 0.45)) for c in cols) + " }")
        if not model and it["base"] and any(f.startswith("p") for f in fields):
            cols = [texture_colour(t) for t in it["base"]]
            fields.append("b = { " + ", ".join(lua_colour(c or (0.45, 0.45, 0.45)) for c in cols) + " }")
        if fields and (cls or any(f.startswith("p") for f in fields) or it["hat"]):
            lines.append(f"        [{lua_str(name)}] = {{ " + ", ".join(fields) + " },")
    lines.append("    },")
    # models, for items the table does not know (other mods' clothes on the game's meshes)
    lines.append("    -- classes by model path (lower case, as ClothingItem:getModel gives it without media/models_x/), for")
    lines.append("    -- clothes this table does not list")
    lines.append("    models = {")
    seen = {}
    for it in items.values():
        for model in (it["male"], it["female"]):
            if model and model not in seen:
                seen[model] = class_of_model(model, it["static"])
    for model in sorted(m for m, c in seen.items() if c):
        lines.append(f"        [{lua_str(model)}] = {lua_str(seen[model])},")
    lines.append("    },")
    lines.append("}")
    lines.append("")
    with open(DATA_LUA, "w") as out:
        out.write("\n".join(lines))


# Previews --------------------------------------------------------------------------------------------------------

PREVIEW_LOOKS = {
    # the concept's two characters (docs/concept/concept-d11-2-own-look.png)
    "fighter": dict(female=True, skin=2, hair=("Long", (0.15, 0.12, 0.1)), beard=None, weapon="2handed",
                    items=[("Trousers_Denim", 0, None), ("Jacket_Black", 0, None), ("Shoes_Black", 0, None)]),
    "woman": dict(female=True, skin=2, hair=("Long", (0.85, 0.75, 0.5)), beard=None,
                  items=[("Trousers_Denim", 0, None), ("Jacket_Black", 0, None), ("Shoes_Black", 0, None)]),
    "man": dict(female=False, skin=3, hair=("CrewCut", (0.3, 0.25, 0.2)), beard=("Full", (0.25, 0.2, 0.15)),
                items=[("Trousers_Denim", 0, None), ("HoodieDOWN_WhiteTINT", 0, (0.55, 0.55, 0.6)),
                       ("Bag_ALICEpack", 0, None), ("Hat_BaseballCap", 2, None), ("Shoes_Black", 0, None)]),
}


HIDES_HAIR = {"nohair": 1, "nohairnobeard": 2}


def look_layers(look, items, specs, direction):
    """A preview look's layers back to front: [(layer id, albedo)] and the body's region albedos; mirrors what
    PlayerLook.compose does in Lua, simply."""
    female = look["female"]
    sex = "f" if female else "m"
    skin_c = texture_colour(f"Body/{'FemaleBody0' if female else 'MaleBody0'}{look['skin']}")
    skin = luminance(skin_c)
    region = {r: skin for r in REGIONS}
    hidden = set()
    worn = []
    hat_category = None
    no_beard = False
    for name, choice, tint in look["items"]:
        it = items[name]
        model = it["male"] or it["female"]
        # a hood, a balaclava, a hat or a mask decides the hair under it, whether or not it draws
        if it["hat"] == "nobeard":
            no_beard = True
        elif it["hat"] and (hat_category in (None, "default")
                            or HIDES_HAIR.get(it["hat"], 0) > HIDES_HAIR.get(hat_category, 0)):
            hat_category = it["hat"]
        if model:
            cls = class_of_model(model, it["static"])
            if cls is None:
                continue
            c = texture_colour(it["textures"][choice]) if it["textures"] else (0.45, 0.45, 0.45)
            c = c or (0.45, 0.45, 0.45)
            if tint:
                c = tuple(a * b for a, b in zip(c, tint))
            if cls in GARMENTS:
                hidden |= hidden_regions(GARMENTS[cls][2])
                order = GARMENTS[cls][3]
                if cls in BAGS and direction not in bag_front(specs[f"{sex}_{cls}"]):
                    order = ORDER_BAG_BEHIND
            else:
                order = ORDER_HAT
                if not it["hat"] and hat_category is None:
                    hat_category = "default"
            worn.append((order, f"{sex}_{cls}", luminance(c)))
        elif it["base"]:
            c = texture_colour(it["base"][choice]) or (0.45, 0.45, 0.45)
            if tint:
                c = tuple(a * b for a, b in zip(c, tint))
            for r in painted_regions(it["base"][0], female):
                region[r] = luminance(c)
    style, colour = look["hair"]
    styles = read_styles("hairStyles.xml", "female" if female else "male")
    if hat_category not in (None, "nohair", "nohairnobeard"):
        style = styles[style]["alternates"].get(hat_category, style)
    hair_white = texture_colour(HAIR_TEXTURE)
    if hat_category not in ("nohair", "nohairnobeard") and hair_class(style, female):
        worn.append((ORDER_HAIR, hair_class(style, female), luminance(tuple(a * b for a, b in zip(hair_white, colour)))))
    if look["beard"] and hat_category != "nohairnobeard" and not no_beard:
        beard, colour = look["beard"]
        worn.append((ORDER_BEARD, "beard_" + beard.lower(), luminance(tuple(a * b for a, b in zip(hair_white, colour)))))
    weapon = look.get("weaponClass") or WEAPON_OF.get(look.get("weapon"))
    if weapon:
        worn.append((ORDER_WEAPON, f"{sex}_weapon_{weapon}", 0.45))
    worn.sort(key=lambda w: w[0])
    body = [(f"{sex}_body_{p}", region[region_of(p)]) for p in PARTS if p not in hidden]
    return body + [(lid, albedo) for _, lid, albedo in worn]


def draw_layers(chosen, piece_of, out, canvas=CANVAS):
    """Puts a look together as LookSprites draws it and writes it: chosen [(layer id, albedo)] back to front;
    piece_of(id) -> (fill, halo), each (rgba, w, h, left, top, scale) in the canvas' pixels or None."""
    W, H = canvas[0] * RES, canvas[1] * RES
    canvas = [[0.0, 0.0, 0.0, 0.0] for _ in range(W * H)]

    def blit(piece, colour, dx=0, dy=0):
        rgba, cw, ch, left, top, scale = piece
        for yy in range(ch * scale):
            for xx in range(cw * scale):
                i = ((yy // scale) * cw + xx // scale) * 4
                a = rgba[i + 3] / 255
                cx, cy = left + xx + dx, top + yy + dy
                if a <= 0 or not (0 <= cx < W and 0 <= cy < H):
                    continue
                c = canvas[cy * W + cx]
                for j in range(3):
                    c[j] = c[j] * (1 - a) + rgba[i + j] / 255 * colour[j] * a
                c[3] = a + c[3] * (1 - a)

    pieces = [(lid, albedo, piece_of(lid)) for lid, albedo in chosen]
    for _lid, _albedo, (fill, halo) in pieces:
        if halo:
            blit(halo, (1, 1, 1))
    for _lid, _albedo, (fill, halo) in pieces:
        if fill:
            for dx, dy in ((GAP * RES, 0), (-GAP * RES, 0), (0, GAP * RES), (0, -GAP * RES)):
                blit(fill, (0, 0, 0), dx, dy)
    for _lid, albedo, (fill, halo) in pieces:
        if fill:
            t = tone_of(albedo)
            blit(fill, (t, t, t))
    rgba = bytearray(W * H * 4)
    for i, c in enumerate(canvas):
        rgba[i * 4:i * 4 + 4] = bytes(int(255 * min(1, v)) for v in c)
    rf.write_png(out, W, H, rgba)


def preview(out, look_name, pose, k, direction):
    """The look rendered straight from the game's files (as render_job renders its layers) and put together."""
    items = read_clothing()
    look = PREVIEW_LOOKS[look_name]
    beards = {n: s["model"] for n, s in read_beards().items()}
    specs = layer_specs(items, beards)
    sex_specs = {lid: sp for lid, sp in specs.items() if sp["female"] == look["female"]}
    if direction not in RENDERED:
        sex_specs = {lid: dict(sp, dirs=tuple(range(1, 9))) for lid, sp in sex_specs.items()}
    phases = POSES[pose][1]
    _key, crops = render_job((look["female"], pose, (k - 1) % len(phases) + 1, direction, sex_specs))

    def piece_of(lid):
        fill, halo = crops.get(lid, (None, None))
        return ((fill[4], fill[2], fill[3], fill[0], fill[1], 1) if fill else None,
                (halo[4], halo[2], halo[3], halo[0], halo[1], 2) if halo else None)

    draw_layers(look_layers(look, items, specs, direction), piece_of, out, canvas_of(pose))


def read_frames_lua():
    """LookFrames.lua as written: ({texture: (path, width, height)}, {layer id: ([its textures], facings, [frames:
    the fill's texture number, x, y, w, h, feet x, y, then the halo's])})."""
    text = open(FRAMES_LUA).read()
    textures = {m.group(1): (m.group(2), int(m.group(3)), int(m.group(4)))
                for m in re.finditer(r'(\w+) = \{ "([^"]+)", (\d+), (\d+) \}', text)}
    layers = {}
    for m in re.finditer(r'(\w+) = \{ \{ ([^}]*) \}, (\d+),\n\s+"([^"]*)" \}', text):
        frames = [[int(v) for v in f.split(",")] for f in m.group(4).split(";")]
        layers[m.group(1)] = (re.findall(r'"(\w+)"', m.group(2)), int(m.group(3)), frames)
    return textures, layers


def frame_of(layer, pose, direction, k):
    """(frame numbers, flipped) as LookSprites picks them: a mirrored facing takes its twin's frame, flipped, half a
    stride on."""
    _textures, dirs, frames = layer
    own = RENDERED if dirs == 5 else tuple(range(1, 9))
    flip = False
    phases = len(POSES[pose][1])
    order = pose_dirs(pose, own)
    if direction not in order:
        direction = MIRROR[direction]
        flip = True
        if pose in CYCLIC:
            k = (k - 1 + phases // 2) % phases + 1
    index = 0
    for p, (_, ph) in POSES.items():
        if p == pose:
            break
        index += len(pose_dirs(p, own)) * len(ph)
    index += order.index(direction) * phases + (k - 1)
    return frames[index], flip


def check(out, look_name, pose, k, direction):
    """The look put together from the generated textures and LookFrames.lua, the way the mod draws it."""
    items = read_clothing()
    look = PREVIEW_LOOKS[look_name]
    beards = {n: s["model"] for n, s in read_beards().items()}
    specs = layer_specs(items, beards)
    paths, layers = read_frames_lua()
    textures = {}
    anchor = (ANCHOR[0] * RES, ANCHOR[1] * RES)

    def cut(texture, x, y, cw, ch, flip):
        if texture not in textures:
            textures[texture] = rf.read_png(os.path.join(ROOT, "Contents", "mods", "TotalBlindness", "42",
                                                         paths[texture][0]))
        tw, _th, px = textures[texture]
        rgba = bytearray(cw * ch * 4)
        for yy in range(ch):
            for xx in range(cw):
                sx = x + (cw - 1 - xx if flip else xx)
                i = ((y + yy) * tw + sx) * 4
                rgba[(yy * cw + xx) * 4:(yy * cw + xx) * 4 + 4] = px[i:i + 4]
        return bytes(rgba)

    def piece_of(lid):
        names = layers[lid][0]
        (ft, fx, fy, fw, fh, fax, fay, ht, hx, hy, hw, hh, hax, hay), flip = frame_of(layers[lid], pose, direction, k)
        fill = halo = None
        if fw:
            left = anchor[0] - (fw - fax if flip else fax)
            fill = (cut(names[ft - 1], fx, fy, fw, fh, flip), fw, fh, left, anchor[1] - fay, 1)
        if hw:
            left = anchor[0] - (hw * 2 - hax if flip else hax)
            halo = (cut(names[ht - 1], hx, hy, hw, hh, flip), hw, hh, left, anchor[1] - hay, 2)
        return fill, halo

    draw_layers(look_layers(look, items, specs, direction), piece_of, out, canvas_of(pose))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--processes", type=int, default=max(1, (os.cpu_count() or 2) - 1))
    parser.add_argument("--cache", help="keep the rendered frames in this file, or pack them again from it")
    parser.add_argument("--preview")
    parser.add_argument("--check")
    parser.add_argument("--look", default="woman", choices=sorted(PREVIEW_LOOKS))
    parser.add_argument("--pose", default="stand", choices=list(POSES))
    parser.add_argument("--frame", type=int, default=1)
    parser.add_argument("--direction", type=int, default=2)
    args = parser.parse_args(argv)
    if args.preview:
        preview(args.preview, args.look, args.pose, args.frame, args.direction)
    elif args.check:
        check(args.check, args.look, args.pose, args.frame, args.direction)
    else:
        main_generate(args.processes, args.cache)


if __name__ == "__main__":
    main()
