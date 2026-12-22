"""The player's own look (design D11): how tools/gen_looks.py sorts the game's clothes, hair and masks into layers,
and packs their frames."""
import contextlib
import io
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import gen_looks  # noqa: E402
import render_figure  # noqa: E402

needs_game = unittest.skipUnless(os.path.isdir(os.path.join(render_figure.MEDIA, "scripts")), "game not installed")


class LookTests(unittest.TestCase):
    def test_masks_hide_the_parts_they_cover_whole(self):
        self.assertEqual(gen_looks.hidden_regions((14, 15, 7, 9)),
                         {"hips", "thighs_l", "thighs_r", "calves_l", "calves_r"})
        self.assertEqual(gen_looks.hidden_regions((12, 13, 3, 5)),
                         {"torso", "upperarms_l", "upperarms_r", "forearms_l", "forearms_r"})
        self.assertEqual(gen_looks.hidden_regions((12,)), set(), "a vest on the chest leaves the waist: the torso")
        self.assertEqual(gen_looks.hidden_regions((3,)), {"upperarms_l", "forearms_l"}, "one arm")

    def test_clothes_draw_as_their_class(self):
        cases = {("skinned/clothes/bob_jacketleather", False): "jacket",
                 ("skinned/clothes/bob_jacketlong", False): "longcoat",
                 ("skinned/clothes/bob_hoodieup", False): "hoodieup",
                 ("skinned/clothes/bob_trousers", False): "trousers",
                 ("skinned/clothes/bob_longshorts", False): "shorts",
                 ("skinned/backpacks/m_duffelbag", False): "duffel",
                 ("skinned/backpacks/m_alice_pack", False): "bigpack",
                 ("skinned/backpacks/alice_pack_rhand", False): None,
                 ("static/clothes/m_baseballcapreverse", True): "capreverse",
                 ("static/clothes/m_baseballcap", True): "cap",
                 ("static/clothes/m_crashhelmetfull", True): "fullhelmet",
                 ("static/clothes/m_bandanamask", True): None,
                 ("static/clothes/m_glasses_sun", True): None,
                 ("static/clothes/m_beret", True): "beanie",
                 ("skinned/clothes/bob_kneepad_l", False): None}
        for (model, static), cls in cases.items():
            self.assertEqual(gen_looks.class_of_model(model, static), cls, model)

    def test_hair_draws_as_the_shape_it_makes(self):
        self.assertIsNone(gen_looks.hair_class("Bald", False))
        self.assertEqual(gen_looks.hair_class("CrewCut", False), "m_short")
        self.assertEqual(gen_looks.hair_class("HatLong", False), "m_hatlong")
        self.assertEqual(gen_looks.hair_class("Hat", False), "m_hat")
        self.assertEqual(gen_looks.hair_class("MohawkSpike", False), "m_mohawk")
        self.assertEqual(gen_looks.hair_class("Bun", True), "f_bun")
        self.assertEqual(gen_looks.hair_class("Longcurly", True), "f_long")
        self.assertEqual(gen_looks.hair_class("BobCurly", True), "f_bob")
        self.assertEqual(gen_looks.hair_class("Demi", True), "f_short")

    def test_model_paths_compare_without_case_or_folder(self):
        self.assertEqual(gen_looks.norm_model("media\\models_X\\Skinned\\Clothes\\Bob_JacketLeather.X"),
                         "skinned/clothes/bob_jacketleather")
        self.assertEqual(gen_looks.norm_model("x:skinned\\clothes\\bob_trousers"), "skinned/clothes/bob_trousers")

    def test_packing_keeps_pieces_apart_in_a_power_of_two(self):
        pieces = [(30, 40), (10, 70), (64, 5), (0, 0), (50, 50)] * 20
        places, width, height = gen_looks.pack(pieces)
        self.assertEqual(width & (width - 1), 0)
        self.assertEqual(height & (height - 1), 0)
        boxes = [(x, y, x + w, y + h) for (x, y), (w, h) in zip(places, pieces) if w]
        for i, a in enumerate(boxes):
            self.assertTrue(a[2] < width and a[3] < height, "off the right and bottom edges: the texture wraps round")
            for b in boxes[i + 1:]:
                self.assertFalse(a[0] <= b[2] and b[0] <= a[2] and a[1] <= b[3] and b[1] <= a[3], (a, b))

    def test_packing_takes_the_smallest_texture_that_holds_the_pieces(self):
        self.assertEqual(gen_looks.pack([(20, 30)] * 4)[1:], (64, 64))
        self.assertEqual(gen_looks.pack([(100, 60)] * 9)[1:], (1024, 64), "of two the same size, the wider")
        self.assertIsNone(gen_looks.pack([(5000, 10)]), "wider than any texture")
        places, width, height = gen_looks.pack([(300, 200), (100, 40), (100, 40)])
        self.assertEqual((width, height), (512, 256))
        self.assertEqual(places[1:], [(301, 0), (402, 0)], "short pieces fill the room left on a taller shelf")

    def test_pieces_too_many_for_one_texture_fill_several(self):
        pieces = [(1000, 500)] * 20 + [(30, 20)] * 7  # sixteen of the big ones fill a texture
        filled = gen_looks.fill_textures(pieces)
        self.assertEqual(len(filled), 2)
        self.assertEqual(filled[0][:2], gen_looks.MAX_TEXTURE, "the first as big as a texture may be, and full")
        self.assertEqual(len(filled[0][2]), 16 + 7, "the small ones fill the room the big ones leave")
        self.assertLess(filled[1][0] * filled[1][1], 4096 * 2048, "the rest in a smaller one")
        self.assertEqual(sorted(i for *_, places in filled for i in places), list(range(len(pieces))), "each once")
        for width, height, places in filled:
            boxes = [(x, y, x + pieces[i][0], y + pieces[i][1]) for i, (x, y) in places.items()]
            for n, a in enumerate(boxes):
                self.assertTrue(a[2] < width and a[3] < height)
                for b in boxes[n + 1:]:
                    self.assertFalse(a[0] <= b[2] and b[0] <= a[2] and a[1] <= b[3] and b[1] <= a[3], (a, b))
        self.assertEqual(gen_looks.fill_textures([]), [])
        with self.assertRaises(SystemExit):
            gen_looks.fill_textures([(5000, 10)])

    def test_frames_come_back_from_their_textures_as_they_went_in(self):
        g = gen_looks
        saved = (g.LOOK_DIR, g.FRAMES_LUA, g.write_data_lua, g.MAX_TEXTURE)
        with tempfile.TemporaryDirectory() as tmp:
            g.LOOK_DIR, g.FRAMES_LUA = tmp, os.path.join(tmp, "LookFrames.lua")
            g.write_data_lua = lambda *_: None
            g.MAX_TEXTURE = (64, 64)  # small: the body's frames need two
            try:
                results = {(female, pose, k, d): {} for female in (False, True)
                           for pose, d, k in g.frame_keys(tuple(range(1, 9)))}

                def piece(n, w, h):
                    return 100 + n, 200 + n, w, h, bytes((n, n * 7, 50, 255)) * (w * h)
                put = [("m_body_head", ("stand", 3, 1), piece(1, 30, 40), piece(2, 15, 20)),
                       ("m_body_torso", ("walk", 2, 5), piece(3, 50, 30), None),
                       ("m_body_torso", ("atk_shove", 7, 2), piece(4, 20, 50), piece(5, 10, 25)),
                       ("m_cap", ("walk", 4, 1), piece(6, 12, 8), piece(7, 6, 4))]
                for lid, (pose, d, k), fill, halo in put:
                    results[(False, pose, k, d)][lid] = (fill, halo)
                with contextlib.redirect_stdout(io.StringIO()):
                    g.write_all(results, {"m_cap": {"dirs": g.RENDERED}}, None, None)
                textures, layers = g.read_frames_lua()
                self.assertEqual(sorted(textures), ["m_body_a", "m_body_b", "m_cap"], "the body's frames over two")
                self.assertEqual(layers["m_cap"][0], ["m_cap"])
                anchor = (g.ANCHOR[0] * g.RES, g.ANCHOR[1] * g.RES)
                for lid, (pose, d, k), fill, halo in put:
                    numbers, flip = g.frame_of(layers[lid], pose, d, k)
                    self.assertFalse(flip, "a facing of its own")
                    for crop_, at in ((fill, 0), (halo, 7)):
                        if crop_ is None:
                            self.assertEqual(numbers[at:at + 7], [0] * 7, "nothing there")
                            continue
                        t, x, y, w, h, ax, ay = numbers[at:at + 7]
                        tw, _th, px = render_figure.read_png(os.path.join(tmp, layers[lid][0][t - 1] + ".png"))
                        got = b"".join(px[((y + r) * tw + x) * 4:((y + r) * tw + x + w) * 4] for r in range(h))
                        self.assertEqual((w, h, got), crop_[2:], f"{lid} {pose}: its pixels")
                        self.assertEqual((ax, ay), (anchor[0] - crop_[0], anchor[1] - crop_[1]), "its feet")
                self.assertEqual(g.frame_of(layers["m_body_head"], "walk", 1, 1)[0], [0] * 14, "an empty frame")
            finally:
                g.LOOK_DIR, g.FRAMES_LUA, g.write_data_lua, g.MAX_TEXTURE = saved

    @needs_game
    def test_the_weapon_in_hand_faces_all_eight_ways_with_only_its_own_swing(self):
        specs = gen_looks.layer_specs({}, {})
        bat = specs["m_weapon_bat"]
        self.assertEqual(bat["dirs"], tuple(range(1, 9)), "in the right hand: a mirror image would hold it in the left")
        self.assertTrue({"atk_2handed", "atk_shove"}.isdisjoint(bat["skip"]), "its swing and the shove")
        self.assertIn("atk_spear", bat["skip"])
        self.assertNotIn("atk_heavy", specs["f_weapon_axe"]["skip"], "an axe swings heavy, as a chainsaw does")
        self.assertNotIn("skip", specs["m_trousers"], "clothes have every pose")

    def test_a_swing_faces_all_eight_ways_and_a_stride_is_mirrored(self):
        self.assertEqual(gen_looks.pose_dirs("atk_2handed", gen_looks.RENDERED), tuple(range(1, 9)),
                         "a swing faces all eight ways: mirrored, it would be the other hand")
        self.assertEqual(gen_looks.pose_dirs("walk", gen_looks.RENDERED), gen_looks.RENDERED, "a stride is mirrored")

    @needs_game
    def test_a_weapon_draws_as_its_own_shape(self):
        classes, kinds = gen_looks.read_weapons()
        cases = {"HandAxe": "handaxe", "FireAxe": "axe", "WoodAxe": "axe", "Machete": "machete", "Crowbar": "crowbar",
                 "FryingPan": "pan", "Shovel": "shovel", "Shotgun": "shotgun", "Katana": "sword", "LeadPipe": "pipe",
                 "BaseballBat": "bat", "HuntingKnife": "knife", "Screwdriver": "small", "SledgeHammer": "sledge",
                 "Hammer": "hammer", "SpearCrafted": "spear", "SpearStone": "spear", "PickAxe": "pickaxe",
                 "LongHandle": "plank", "PickAxeHandle": "club", "Molotov": "throwable", "Handgun": "pistol",
                 "Revolver": "revolver", "M14": "assault", "HuntingRifle": "rifle", "ChairLeg": "club"}
        for model, cls in cases.items():
            self.assertEqual(classes.get(model), cls, model)
        self.assertEqual(set(classes.values()), set(gen_looks.WEAPONS), "every class is used, and only those")
        self.assertEqual(kinds["handaxe"] & {"1handed"}, {"1handed"})
        swings = gen_looks.weapon_swings("handaxe", kinds)
        self.assertTrue({"atk_1handed", "atk_floor1handed", "atk_shove", "atk_stomp"} <= swings)
        self.assertNotIn("atk_knife", swings)
        self.assertEqual(gen_looks.weapon_swings("pistol", kinds), {"atk_handgun", "atk_shove", "atk_stomp"},
                         "a gun has no strike at the floor")

    def test_an_unknown_weapon_goes_by_its_folder_and_its_script(self):
        self.assertEqual(gen_looks.weapon_class("Thing", "weapons/2handed/Thing"), "plank", "else by its folder")
        self.assertIsNone(gen_looks.weapon_class("Thing", "WorldItems/Thing"))
        self.assertEqual(gen_looks.weapon_kinds({"SwingAnim": "Bat", "TwoHandWeapon": "true"}), {"1handed", "2handed"})
        self.assertEqual(gen_looks.weapon_kinds({"SwingAnim": "Spear", "TwoHandWeapon": "TRUE"}), {"1handed", "spear"})
        self.assertEqual(gen_looks.weapon_kinds({"SwingAnim": "Handgun", "Ranged": "true"}), {"handgun"})
        self.assertEqual(gen_looks.canvas_of("atk_floor2handed")[1], 300, "a strike at the floor reaches further down")
        self.assertEqual(gen_looks.canvas_of("atk_stomp"), gen_looks.CANVAS)

    def test_frames_follow_the_order_the_mod_reads_them_in(self):
        keys = gen_looks.frame_keys(gen_looks.RENDERED)
        self.assertEqual(keys[0], ("stand", 1, 1))
        self.assertEqual(keys[2], ("stand", 3, 1), "a pose held still has all eight facings")
        self.assertEqual(keys[8], ("walk", 1, 1), "after standing's eight")
        self.assertEqual(keys[8 + 8], ("walk", 2, 1))
        self.assertEqual(keys.index(("atk_1handed", 3, 1)), keys.index(("atk_1handed", 1, 1)) + 2 * 3,
                         "a swing has its own frames in every facing")
        self.assertEqual(len(keys), sum((5 if pose in gen_looks.CYCLIC else 8) * len(p)
                                        for pose, (_, p) in gen_looks.POSES.items()))


if __name__ == "__main__":
    unittest.main()
