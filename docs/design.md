# Design

Gameplay intent and design decisions. The original brief is [master-spec.md](master-spec.md); this file
records decisions and clarifications made after it. Where they conflict, this file wins.

## Core fantasy

The character is completely blind. The world is dark. The player perceives surroundings only through
sound, rendered as a temporary, imperfect visual echo that fades. Not ESP, not a black-screen challenge
(spec §1, §36, §37).

## Decisions

### D19: Losing an eye, or both, during the game (owner, 2026-12-24)

Sight can be lost in play: a head wound from a zombie or a blade, a fall on glass or stones, a car, a deadly poison.
The owner's rules: it must not be easy («Тобто не так, що нас там зомбі покусав, і ми 100% втратили зор»), it must
show in the interface, it is on by default, and every chance is a world setting.

- **Each eye has its own state:** healthy, **blind** (there, but it sees nothing) or **lost** (gone). One eye out is
  worse sight on that side; both out is Total Blindness with echolocation, as with the trait.
- **Total Blindness picked at character creation is both eyes blind.** It works as it did, in old saves too, and adds
  no lines to the health panel.
- **Cures:** the serum and the eye surgery reach a blind eye, never a lost one; a lost eye needs a transplant (another
  player, a zombie's eye), which the world settings can switch off. With one eye lost and the other blind, the serum
  still helps.
- **Accepted limit:** the game computes one symmetric field of view, so for it the character still sees both sides,
  "like intuition".
- **Defaults for the causes** (stage 3): a head wound from a zombie 10 %, from a blade 25 %, a fall on glass or stones
  10 %, a car 10 %, a deadly poison 20 % and always both eyes; otherwise both at once 1 in 10. Closed helmets and masks
  protect well; ordinary glasses a little, and broken ones make it worse.
- **Blind or lost, by the cause:** a zombie's scratch, stones, a car and poison blind an eye; a zombie's laceration or
  bite, a blade and broken glass destroy it, and so does anything that gets it through ordinary glasses. A blind eye is
  not destroyed later. A deaf character can lose only one eye.
- **A car counts only when it hits**: from about 20 km/h, once an impact. A nudge, or the wheels over somebody
  lying, costs no eye (Claude's choice, found in the multiplayer test).
- **In multiplayer** the server alone decides, every player's eyes are known to everyone (a surgeon has to see them), and
  the messages come in each player's own language.
- **The transplant:** the eye comes from a zombie dead for at most 12 hours, cut out with an enucleation spoon; at First
  Aid 0 half of the eyes are ruined, at 10 none. In an eye container it keeps for a day (about five in a fridge, by the
  game's own food rules), bare for two hours. Another player with First Aid 10 puts it in, under the conditions of the
  eye surgery. 25 % (a world setting): the new eye sees; otherwise it stays in but is blind, for the serum or the surgery.
  The spoon and the container spawn next to scalpels.
- **An infected eye** is the only state with time to act. The owner: «антибіотики вбити інфекцію, а каплі для глаз, щоб
  обеззаразити». An infected head wound (the game's own wound infection) reaches an eye that sees with a chance of 50 %
  a day; while one eye is infected, the other's chance is multiplied by the "both at once" one (1 in 10). The eye still
  sees, and left alone goes blind in 3 days, never lost. **Drops** hold it back for 8 hours and keep a new infection
  off; **antibiotics** (vanilla's, about 4 hours a dose) kill it, twice as fast with the drops: one dose with drops
  cures a fresh infection, a late one takes about three. Chance and days are world settings. The numbers are
  Claude's proposal, not yet tried by the owner.
- **Eye drops**: ten doses a bottle, found where vitamins are (bathrooms, pharmacies, clinics), at 0.4 of their weight.
- **One-eyed sight:** the owner picked look B, the dark side, out of three
  ([concept](concept/concept-d19-one-eye.png)). Ahead stays visible; from about 30 degrees off the gaze round to right
  behind, the blind eye's side is almost black, and zombies there are not drawn. The body and what is within a tile and a
  half stay clear. The game itself does not know: its field of view cannot be bent from Lua, so for its own rules the
  character still sees both sides (accepted by the owner). In multiplayer other players are only covered by the dark.

Built in stages: 1 the eyes' states and how they show; 2 one-eyed sight; 3 the causes; 4 infection,
drops, serum and surgery; 5 the transplant; 6 multiplayer, old saves, docs.

### D1 — Echo reveals geometry as dashed outlines (owner, 2026-09-28)

The whole world is dark. Echolocation does not just mark *where a sound came from*; it reveals the
**obstacles around it** — walls and objects are traced with **dashed / dotted lines**, then fade back to darkness.

Consequences:
- The core echo visual is world geometry in dashed lines, not a point blip. A marker at the sound source
  may remain as a secondary cue (assumption, to confirm).
- Geometry reveal is part of the core loop, not the "advanced visualization" of spec Phase 10. Phase
  sequencing in `phases.md` must bring it forward (proposal: right after the first echo, spec Phase 6).

### D2 — Echolocation is cast actively with a key; zombies hear it (owner, 2026-09-28)

The player presses a key, the character makes clicking sounds, and that click sends the revealing wave out
from the player. The click is a **real in-game noise**: zombies can hear it and react.

Consequences:
- Seeing costs noise. This is the core risk/reward of the trait: you have to reveal yourself to see.
- Answers the former Q1 (who emits the wave): the player's click is the primary emitter.
- The click must go through the game's own noise system, the same one zombies use to hear the player,
  not be faked on the mod side, so zombie reaction stays vanilla.
- Needs a custom key binding and a click sound.

### D5: Spec v2, a scanned snapshot world (owner, 2026-09-29)

[spec-v2.md](spec-v2.md) supersedes the dashed-outline model of D1.
- **Look.** Echolocation shows the world's **real geometry**, not outlines. Trees, roads, buildings,
  zombies and vehicles must stay recognizable, drawn in a dark monochrome style with light scan lines.
- **Pulse.** A click emits concentric rings that propagate from the player and dissipate.
- **Snapshot.** Each scan is frozen: what moved afterwards is not updated, while the world itself keeps
  running.
- **New systems:**
  - the Echolocation skill (range, XP; automatic mode with a strong XP penalty; configurable key and
    settings);
  - recognized versus unknown sounds;
  - persistent spatial memory of structures and routes, which never holds small loot;
  - map and minimap disabled;
  - blind books, audiobooks and shared learning;
  - a rare serum (blindness to Short Sighted);
  - multiplayer surgery (to normal sight).
- D2 (active click, zombies hear it) and D4 (nothing visible but your own body outside a scan) still hold.
- The technique for the scanned look is being chosen by the rendering spike (testing.md S0). The
  assessment is in [v2-assessment.md](v2-assessment.md).

### D6: v2 defaults taken without the spike test (2026-09-29; the owner may override)

The owner chose to continue without the separate rendering test, so the assessment's recommendations are
built as they stand:
- **Static world shown live, moving characters frozen.** Walls, roads and trees cannot move, so live and
  frozen are identical for them. Zombies are hidden live and drawn frozen at the pulse moment.
- **Frozen characters are real models with dark scan lines.** They keep their look and pose, with the
  animation stopped; they are not fully monochrome.
- **The `screen.frag` override is accepted.** It is a documented incompatibility with other mods that
  replace that shader.
- **Both techniques ship.** "Scanned world (shader)" is the default; "Tile snapshot" is the fallback in the
  mod options, so the final test can compare them without a new build.

### D18: The second serum always works (owner, 2026-11-02)

In the test the owner injected three serums and stayed blind: «чи це нормально що я зробив всі інєкції … і не зміг
вилікувати сліпоту, який там шанс??». It was 10 % an injection, and with two serums per world a character who found
both was cured only 19 % of the time (three failures in a row are 73 %). Asked whether to keep two serums but
guarantee a later injection, or simply raise the chance, the owner took the guarantee: «давай гарантію». A build
that guaranteed the world's last serum instead (a misreading of «останній флакон на весь світ гарант», reverted)
drew the owner's confirmation of this one: «ти другу по рахунку гарантом отримаєш, інші ні, тобто у кожного свій
рахунок, але на світ флакони два тільки».
- **An injection works with `SerumSuccessChance` (now 25 %), and always from the character's
  `SerumGuaranteedAfter`-th one on** (a new sandbox option, 2 by default; 0 switches the guarantee off). With the
  defaults, finding both of a world's serums cures for sure, and a lucky first one leaves the second for another
  blind player. Finding them, in labs and military storage, stays the hard part.
- **Counted per character** (account and character name) in world ModData, on the server in multiplayer. Not in the
  player's modData: a client sends its whole copy there when its memory changes, which would undo a count the server
  kept.
- **Not done:** a guarantee on a third injection (the owner's first idea): with one dose a serum and two serums a
  world there is no third; several doses a serum would be a different item. A guarantee for the world's last serum,
  whoever injects it (built and reverted the same day).
- Changes spec v2 §53 (the chance alone decides) and the V7 default of 10 %. Worlds made before keep their saved
  chance; the guarantee applies to them with its default.

### D17: What you hold as itself; stomping and striking down at a zombie lying at your feet (owner, 2026-11-02)

«В нас модель не показує нормально те що в руках знаходиться, тобто якась зброя, навіть сокира, показується як нож»
and «немає анімації коли ми бємо лежачего зомбі ногами». The hand drew one of seven shapes by the game's variable
`Weapon`, so a hand axe, a machete or a pan (all `1handed`) were the same short pipe, which reads as a knife; at a
zombie lying close the game stomps (a shove becomes `Bob_AttackFloorStamp`) or strikes down at the floor
(`AimFloorAnim`), and the figure shoved with its hands or swung through the air. A concept
([concept/concept-d17-hands-stomp.png](concept/concept-d17-hands-stomp.png)) showed seven weapons now and as their
own shape, and the stomp and a bat's strike at the floor; the owner picked «~30 класів форм» and «Ногою + удар зброєю
вниз»:
- **What you hold draws as its own model's class**: 31 shapes, each one of the game's own weapons (a knife, small
  tools, a cleaver, a machete, a sword, a hand axe, an axe, a pickaxe, a hammer, a sledgehammer, a crowbar, a pipe, a
  short club, a bat, a plank, a pan, a shovel, a rake, a pitchfork, a spear, a hockey stick, a racket, a guitar, an
  umbrella, a paddle, something thrown, a pistol, a revolver, a shotgun, an assault rifle, a rifle). Each of the game's
  ~450 weapon models is sorted into one by its names and folder; a model the mod does not know (another mod's) is drawn
  by the game's `Weapon` variable as before.
- **At a zombie lying at your feet** the figure does what the game does: a shove there is the game's stomp (the knee
  up, the heel down, with or without something in hand), and a swing with a one-handed weapon, a knife, a two-handed
  one, a spear or a heavy one is that kind's strike down at the floor; three frames each, as the other swings. A gun
  still shoots.
- **Not done:** each of the ~356 weapon meshes as itself (about 130 MB more and hours of rendering, for little more
  than the classes show); the stomp's own variants with a two-handed weapon or a gun (`StompBat`, `StompRifle`...):
  the figure stomps the default way and its weapon follows that hand.
- Refines D14 (swings and what is held).

### D16: Poles, bushes and stones as themselves; trash on the ground as a low heap (owner, 2026-10-23)

«Стовпи не показуються в ехо взагалі, по друге кусти теж не показуються, в трете мусор не треба показувати як
мусорники, ти або показуй як купу чогось, або не показуй взагалі, теж саме з камнем, якщо великий камень, то покажи його
як камень». The echo knew furniture only by words in a tile's name, and anything else only when it was solid: street
lamps, signs, meters and bushes are neither, trash on the ground was named "Trash" (a bin's word), and stones fell to
the plain block. A concept ([concept/concept-d16-street.png](concept/concept-d16-street.png)) showed a street now and
proposed, with trash as a low heap (A) or not at all (B); the owner: «Сміття — варіант A, низькою купкою. Решта як на
концепті»:
- **Poles** are thin posts: tall with a head (a street lamp, a pylon's leg, a flag pole), a sign with its plate (a stop
  sign, a street or road sign), short with a cap (a parking meter, a post, a standpipe). The game tells them by the
  collision shape it gives a tree (`PhysicsShape Tree`), by stopping cars while not solid, or by their names; nothing on
  a square's edge (a damaged fence) and nothing hanging on a wall (a barber's pole) is one.
- **Bushes** are crowns on the ground, rounder than a tree's: low (wild bushes, low hedges, berry bushes) or chest high
  (tall hedges), told by the flag the game clears bushes by (`canBeCut`), its `Bush` property, or their names.
- **Stones** are low rounded lumps: a boulder is one stone over all the squares it takes (2 x 2 or 2 x 1, from its sprite
  grid), a flat rock a low one; small stones one walks over are not shown. The mining boulders of build 42 are stones
  too.
- **Trash on the ground** (and what a car knocked down: a stop sign, a meter) is two low heaps (variant A), never
  remembered; a bin or a dumpster stays a bin (`IsTrashCan`).
- **Gravestones**, invisible before for the same reason, are low upright slabs.
- Refines D7 (furniture by kind) and D8 (look G).

### D15: Zombies that reel and fall echo, and so does a running engine (owner, 2026-10-21)

«Коли зомбі падає чи починає відходити від удару, його анімація не змінюється, хоча по логіці він має пустити ехо від
себе, оскільки рухаеться та видає якийсь звук та рухи», and «коли ми сідаємо в авто та заводимо його ... від
заведенної машини постійно має йти ехо, в такий ситуації в нас не буде таке що старе положення авто залишилося на
місці, а наш персонаж поїхав на повітрі, але щоб не було абьюзу, треба різати круг обзору, наче втрачається фокус».
Concepts at the game's scale ([concept/concept-d15-1-zombie-hit.png](concept/concept-d15-1-zombie-hit.png),
[concept/concept-d15-2-car-engine.png](concept/concept-d15-2-car-engine.png)); the owner: «з падінням я згоден 1й
варіант гуд», and for the car «давай зробимо 4 клітинки»:
- **A zombie flung back, knocked down or killed sends an echo of its own** as it starts (2 tiles), caught in that pose
  (the game's own `Zombie_StaggerBack` and `Zombie_Death`), and another as it hits the floor (3 tiles), caught lying
  (D14). Only zombies the player hears (Hearing's range, their floor). A flinch sends none, nor does getting up; a
  zombie found lying already makes no thud. Several at once echo one at a time, nearest first, a tenth of a second
  apart; one waits its turn a second at most, and sends its thud instead if it lands meanwhile. The engine knows these moments as states (`StaggerBackState`, `ZombieFallDownState`), which Lua can compare.
- **Frames of a clip that travels stand where the zombie stands:** a stagger carries the body over a metre back, and
  the game moves the zombie by that, so these frames are rendered with the root pinned over the feet.
- **A running engine echoes**: while the player sits in a car whose engine runs (driver or passenger, standing or
  driving), the car sends a pulse every half second, more often as it goes faster (a quarter of a second from 40
  km/h; the owner left the pace open, this one was proposed), reaching **4 tiles past the car's body** (sandbox
  `EchoEngineRadius`), never further than the player's own echolocation. These pulses make no noise of their own and
  give no experience.
- **"Losing focus":** in that car every pulse of the player's reaches no further, the click's and the echoes of their
  own sounds too, however far their echolocation reaches.
- **Your car goes with you:** the car the player sits in is drawn where it is, under their figure, as a fresh echo of
  it, with whoever sits with them, and pulses leave them out, so no picture of it stays behind and nobody drives in
  the air. Its door sends a pulse as the player gets in (and the car leaves the pictures it stood in) and as they get
  out (it shows where it stands). Someone in another car shows sitting.
- **Pulses yield to each other sensibly:** with more pulses at once than are shown (four), a running engine's go
  first, so its steady pulses never push out a click's picture or a zombie's.
- Refines D9 (pulses from sounds) and D14 (lying zombies).

### D14: Your swing, the weapon in your hands, zombies lying down (owner, 2026-10-20)

«Немає анімації удару, я не розумію коли я бью» and «коли зомбі лежить теж не показує що він лежить». A concept
([concept/concept-d14-combat.png](concept/concept-d14-combat.png)) showed the swing without a weapon (A) and with it in
hand (B), and a zombie on its back and on its front; the owner: «варіант В, але коли немає зброї повинна бути анімація
пихання», and the zombies as shown:
- **Your swing** is the game's own (by the animation variable `Weapon` the game picks its swings by): one-handed,
  knife, two-handed, spear, heavy, handgun, rifle, three frames each (raised, striking, gone through), from the moment
  the game starts the swing (`OnWeaponSwing`). With nothing in hand, or shoving, it is the game's shove.
- **What you hold shows in your right hand** whenever you hold it, as the closest of seven of the game's own weapons
  (a pipe, a knife, a bat, an axe, a spear, a pistol, a rifle).
- **The same hand and the game's own swing in every facing.** Found checking the frames against the game's own
  render: a mirror image (how three of the eight facings of a stride are drawn) holds the weapon in the left hand and
  swings another way. Swings are rendered in all eight facings, as poses held still are, and the weapon in all eight
  in every pose.
- **A zombie lying on the floor** (knocked down, or lying still like the dead) lies on its back or front, as the game
  has it. A person lying shows sitting on the ground (no frames of their own).
- **The cost:** the mod grows from 71 to 128 MB; your own look takes about 165-200 MB of video memory instead of 140
  (frames that need more than one 4096 x 2048 texture fill as many as they need, not one twice as big), the zombies'
  frames 8 MB more (48 MB with the people's). Textures stay loaded once used, as the game's own do: every new kind of
  clothing worn adds its own.
- Refines D10 and D11.

### D13: Only your own floor (owner's report, 2026-10-20)

«Коли ти знаходишся на інших поверхах будинку, а зомбі десь зверху чи знизу, то в тебе вони зявляються перед носом,
наче біля тебе». Hearing measured distances across the floor only, so a zombie upstairs was heard as a neighbour and
drawn where it was, a level up: in the isometric view that is right by the player. Now the echo shows only the
player's floor (a character half way up the stairs is still on the floor below): zombies and sounds on other floors
are neither shown nor recognized, a pulse sent on another floor is not drawn while the player is elsewhere (it shows
again when they come back, while it lasts), and a figure following its character hides when it goes to another floor.
Remembered structure already kept to its floor (D4). The game's own sounds of other floors are still heard.

### D12: Sharp figures up close (owner, 2026-10-19)

After seeing D11 in the game the owner found their character «трохи шакально». Up close the game stretched the frames
(made for zoom 1) about 2.2 times, their edges were stepped, the face was a flat patch; with the game's texture
compression (on by default; off on the owner's machine) they would have been blocky too. A concept at the owner's zoom
([concept/concept-d12-sharper.png](concept/concept-d12-sharper.png)) showed now, smoothed at the same size (variant 1)
and the same twice as fine (variant 2); the owner took variant 2, for zombies and other people too:
- **Frames twice as fine** (384 px a level), drawn three times finer still and averaged down: sharp up close, smooth
  edges, the face's eyes, brows and mouth from the skin's own texture, folds and seams from the clothes' textures.
- **Textures load uncompressed** (`Texture.getSharedTexture(path, 0)`; `getTexture` when that fails).
- **Poses held still face all eight ways** (standing, sitting, crouched, low): a mirror image would put the other knee
  down, and the figure would change knees as it turned. Strides keep five facings and mirror the other three half a
  stride on.
- **The cost:** the mod grows by about 45 MB; your own look takes about 140 MB of video memory instead of 35, the
  people's and zombies' frames 40 MB instead of 16.
- Refines D10 and D11.

### D11: You as everyone sees you, crouching too (owner, 2026-10-19)

After playing D10 the owner found three things: «під деякими углами все одно бачимо стару графіку» (also zombies «іноді
скаче до старого варіку»), «він не вміє присідати, тобто чисто механічно він це робить, але не видно», and «а ми не
можемо не дефолт якогось перса показувати, а саме такого який в грі бачуть всі, зомбі то ладно можна дефолт». The
first was a bug (the game's `%` keeps a negative sign; fixed in V24). Concept screens came first
([concept/concept-d11-1-crouch.png](concept/concept-d11-1-crouch.png), `-2-own-look.png`); the owner took all four
crouching poses and variant B:
- **Crouching shows**, from the game's own animations: crouched still (`Bob_IdleSneak`), sneaking (`Bob_WalkSneak`),
  low by a wall as the game crouches by cover (`Bob_IdleLowSneak`, `Bob_WalkLowSneak`) and running crouched
  (`Bob_RunSneak`), each with its own stride so the feet do not slide.
- **You look like yourself (variant B):** your body (a man's or a woman's), skin, hair style and colour, beard, hat,
  bag and clothes with their shapes, in black and white with the people's white outline. Every worn item draws as the
  closest of the game's own meshes (about twenty classes: trousers, shorts, a jacket, a long coat, a padded jacket, a
  hoodie, a hood up, a sweater, a vest, an apron, a poncho, a coverall, four kinds of bag, six of hat), in the tone of
  its own texture and tint; clothes that are textures on the body (T-shirts, shirts, dresses, shoes) tone the body
  regions they cover; under a hat the hair is the style the game puts under that hat, a hood or a full helmet hides
  it, a mask hides the beard. Patterns (a check, a print) do not show, only tones. It changes as you change clothes.
- **Rejected:** variant A, the clothes only as tones on the body (no coat, skirt or hood shape); the live model through
  the screen shader (D10: it would lie under the echo's solids), and the UI model, which Lua cannot make black and
  white.
- **Zombies and other people** keep the default figures (D10).
- Refines D9 and D10's own figure.

### D10: People and zombies as the game's own models in black and white; you among the furniture (owner, 2026-10-19)

After playing D9 the owner found the line figures crude: «дуже шакально виглядає головний герой та зомбі, ти можеш
взяти просто оригінальний образ зомбі та зробити їх чорнобілими їх контур обвести, так і головного героя»; also «коли
ми щось використовуємо, текстура гг сідає поверх всього» (sitting, the figure was drawn over the table) and the car's
dashboard did not show. Concept screens came first, made from the game's own model files
([concept/concept-d10-1-figures.png](concept/concept-d10-1-figures.png), `-2-sitting`, `-3-dashboard`); the owner:
«Беру всі три пункти як на концептах»:
- **Figures are the game's own models in black and white**, outlined: white for people (you included, with a dark gap),
  red for zombies. They are frames rendered from the installed game's files (the body model, vanilla animations,
  clothes as the game lays them) by `tools/gen_figures.py`, in eight directions: people stand, walk and run (a stride
  of eight frames each), sit on furniture and on the ground; zombies stand, walk, lunge and crawl. A pulse's zombie
  still stands frozen in its pose and facing at the click; a weaker echo is a darker figure, never a see-through one.
  Everyone of a kind wears the same (the echo shows shapes, not clothes). Animals stay the echo's silhouettes.
- **Rejected:** showing the live model through the screen shader (the engine's outline highlight as a mask). It would
  always lie under the echo's solids, so a zombie could not stand in front of a table and behind a chair, and it would
  move in real time, which breaks the snapshot.
- **You stand among the furniture**: what stands in front of you near you (a table, a counter, a low wall) is drawn
  again over your figure; what is behind you stays behind; sitting, the seat under you stays under you.
- **The dashboard**: nothing in vanilla's code ties it to the darkness and the game's own panel reads well on black, so
  the mod checks a moment after you take a seat, logs what it found, and shows it again for a driver if it is hidden.
- Refines D9's own figure (now the game's model, walking with the game's own stride) and D8's characters.

### D9: The floor, echoes of your own sounds, characters you keep hearing, your own silhouette (owner, 2026-10-19)

After the first look at G in the game the owner asked for four changes: «ехолокація коли кидає імпульси не підсвічує
підлогу», «коли ми всякі звуки робимо, наприклад відкрили двері, то теж повинен імпульс іти і показувати ехо», «якщо
ми постійно чуємо зомбі, то його модель в ехо не повинна пропадати», and the character «як статика на екрані … треба
його теж показати чорнобілим в ехо». Concept screens came first ([concept/](concept/), `concept-g2-*.png`); the owner
chose «підлога 1» indoors and outdoors, and «все інше гуд» for the rest:
- **Floor.** Every square the wave reached carries the same screen rows as the solids, dimmer (about 0.38 of a solid's
  rows next to the origin), flashing as the wave arrives, and fading out from half the range to its edge, so the range
  itself is never drawn. It stays and fades with the picture. Outdoors that is a soft patch around where the pulse was
  sent. Rejected: tile seams on the floor (2), and a floor lit only under the passing wave (3).
- **Your own sounds send pulses.** From where the sound was made, as far as it is loud: a door or a window opened or
  closed about 3 tiles, a smashed window 6, shots, blows and loud work (hammering, sawing, breaking) by loudness up to 8.
  Steps and the voice (a shout or a whisper) send none; neither does the click's own noise. A small pulse sweeps
  through the larger picture only inside its own front, so opening a door leaves the rest of the click's picture
  standing: a player sees up to four pulses at once, each newer one over the older ones inside its front.
- **Characters you keep hearing stay.** A zombie (or an animal, a person) heard clearly enough to be recognized stays
  as its silhouette where it was last heard while it keeps being heard; each new sound moves and turns it there with a
  short flash; after 3 s of silence it fades out over 1.5 s. Between two sounds nothing of where it goes is shown.
  Whichever is newer, the pulse's silhouette of it or the heard one, is the one drawn.
- **You are a white silhouette in the echo's language,** not the game's coloured model: the people's figure with
  rows, white, facing as you face. Its legs and arms swing with the distance you cover (a walk; a longer, leaning
  stride running), so the feet never slide; it stands when you stop and sits when you sit. It replaces the UI model
  (`ISUI3DModel`), whose animation stood still in the game and which Lua cannot tint.
- Refines D4 (your own body is still the only thing of the world that always shows) and D8.

### D8: Look G, the echo as solids made of level rows (owner, 2026-10-19)

The owner looked at the V18 line drawings in the game (two short runs on 2026-09-30) and rejected their look before
the full test. Before any code, a concept renderer ([concept/echo-concept.html](concept/echo-concept.html): the game's
own projection, the owner's 1920×1200 screen, level 0 range, and only what the mod can draw) showed the committed look
next to alternatives, round by round, until the owner chose **G**:
- **Look.** Every detected object is a few simple solids drawn back to front. Each face the camera sees is black, so
  nearer things hide what is behind, and carries **level rows**: 1-px lines every 5 screen pixels that line up across
  the whole screen, so the whole picture reads as one image made of rows. Thin outlines trace every edge and corner,
  with a soft glow near the player. Details (door panels, a fridge's doors, a stove's burners, book spines) are fine
  lines cut into the rows. Zombies are solid **red** silhouettes with rows; people and animals white.
- **Wave.** The front is a ring on the floor drawn only where the wave went (walls stop it), with two fainter ripples
  behind it; surfaces flash as it reaches them, then the picture holds and fades. The owner: «як йде хвиля це гарно
  ти зробив, так і зробимо».
- **Memory** draws the same solids dimly: blue-grey outlines and rows every 10 px, no details, no door leaves, no
  characters. Recognized sounds use the pulse's look.
- **Rejected on the way:** the committed thin wireframe; A, dark shaded volumes with glowing edges; B, a point cloud;
  C, outlines only; D, lines along each face's own direction; E, the wave's own rings drawn on every surface; F, rows
  with no outlines at all (edges only as brighter row ends). «Всі лінії йдуть горизонтально, щоб малювалась загальна
  картина» decided for rows; outlines (G over F) because the owner kept C's contours as half of the request.
- **Technique.** A face's rows are one textured quad: a tall texture of 1-px rows, its v taken from the screen y
  (`renderPoly` with a UV per corner, [game-api.md](game-api.md#drawing-primitives)); black faces are plain quads.
  The text above a player's head is drawn before our overlay, so faces leave room for it while it shows.
- **Workflow.** Visual changes are shown as a concept image before code. The owner: «перед тим як виправляти ти робиш
  мені концепт скрін, щоб я не витрачав час на заход в гру».
- Refines D7's look; D7's other points (the shader only paints black, everything is drawn per player, memory keeps
  structure) still hold.

### D7: Spec v3, echolocation as abstract shapes of detected objects (owner, 2026-09-29)

After first seeing the shader picture in the game, the owner rejected it: it was the real camera image revealed in
a circle and filtered ([spec-v3.md](spec-v3.md)). Echolocation must be a separate representation built from the
objects a pulse detects, drawn for the blind player only, and remembered. Decided with a mockup:
- **Look.** Walls are striped planes, doors frames with an opening, windows frames with a cross, fences rows of
  posts, furniture outlined volumes by kind (table, seat, bed, cabinet…, from the tiles' own names), trees a trunk and
  canopy rings, stairs steps, vehicles wireframes. Characters are **skeletal striped silhouettes**, frozen as they
  stood at the pulse. Nothing of the game's own image is shown.
- **Darkness.** The screen shader only paints the world black (the player's own halo texts stay visible); the mod's
  Lua draws everything perceived on top, per player. No other technique ships.
- **Memory** keeps structure (walls, doors, windows, fences, furniture by kind, stairs) and draws it in the same
  language, faint; characters and open door leaves are never remembered.
- Replaces D5's "real geometry" picture and D6's frozen character models and tile snapshot. D2 and D4 still hold.

### D4: Only your own character is visible (owner, 2026-09-29)

> Не має бути жодної видимої області, окрім перса. Все темне; перешкоди чи речі обрисовуються білими
> лініями, коли на них попадає ехо. Показувати область зору теж не треба, вона під капотом.

- The screen shows **nothing of the world**: no clear circle, no vignette, no dimmed surroundings. Only the
  player's own character is drawn, together with the UI.
- Obstacles and things appear **only** as **white** outlines when an echo reaches them (refines D1).
- Perception range (hearing/echo radius) exists internally and is **never drawn**.
- Rejected: the SearchMode vignette, which leaves a clear oval of the world around the player and also
  darkens the character itself.

### D3: Trait defaults for the prototype (taken by default on 2026-09-28; the owner may override)

- **Cost −12** (gives 12 points), equal to Deaf, the largest vanilla negative trait. This is temporary:
  spec §19 says balance follows playtests of the finished echolocation.
- **Mutually exclusive with Deaf.** Echolocation depends on hearing, so Blind + Deaf would be unplayable.
  Hard of Hearing is left open for now (its id is unverified). It could later weaken echolocation instead.
- **Disabled in multiplayer** until the click noise is relayed to the server (technical-research.md →
  Multiplayer). The script flag was set, but 42.21 character creation ignores it, so it was a convention rather
  than enforcement. **Lifted (2026-09-29):** V9 showed the click reaches the server by itself and moved XP and
  memory there, and eye surgery needs a second player, so the flag is now `false`.
- The description admits it is a prototype, so it does not promise effects that are not implemented (spec §7).

## Design choices taken by default

The owner asked to build all phases before testing (2026-09-29). The proposed defaults below are therefore
implemented as they stand; the values live in `Config.lua`. They are **not confirmed by the owner yet**
and are expected to change after the first playtest.

| # | Question | Proposed default |
|---|---|---|
| Q2 | How does the reveal appear? | An expanding wave front: dashed lines appear as the front passes an obstacle, then fade. |
| Q3 | What gets outlined? | MVP: walls, doors, windows. Later: large objects (furniture, containers, trees, vehicles); zombies/characters as transient silhouettes only at echo time. Floor items: no. |
| Q4 | Does the wave pass through walls? | No — it stops at the first wall and reveals only surfaces it reached (spec §20: not X-ray). |
| Q5 | Do passive sounds reveal anything besides the click? | Loud external sounds (doors, shots, zombie noise) show only a faint marker at the source, with no geometry. Own footsteps show nothing. Geometry comes from the click only. |
| Q6 | Is the click limited? | A pause between clicks against spamming: 1.2 s in code until 2026-10-22, then a server setting (`EchoClickCooldown`, 0.3–10 s), 0.8 s by default (owner: «давай зробимо як окреме налаштування, але за замовчуванням зробимо 0.8 с»). |
| Q7 | One click strength or several? | One click in the MVP. Later maybe tap = quiet/short radius, hold = loud/long radius, which also attracts zombies from further away. |

## Technical implications for Phase 0

Hypotheses to verify, **not** facts about the API:
- Lua can read per-tile geometry (walls, doors, windows, objects) around a point.
- Lua can project isometric world coordinates to screen coordinates.
- Lua has a line/primitive drawing path in screen space, rendered above the darkness layer.
- The chosen darkness method does not also hide the echo overlay or the player sprite.
- A mod can register its own key binding (and it shows up in the game's key settings).
- A mod can play a custom sound on the player character.
- A mod can emit a world noise at a position and radius that zombies actually react to.

Candidate render approaches (to evaluate in Phase 0):
- **Custom overlay** — build edges from tile data, project to screen, draw dashed lines ourselves. Full
  control over style and fading; shapes are approximate (wall planes, tile boxes).
- **Engine object outlines** — reuse any built-in object outline/highlight on real objects. True
  silhouettes, but limited style and dependent on how darkness is implemented.

## Open questions

- Q2–Q7 above: confirm or change after the first playtest.
- Is the zombie hint (a short tick on sound rings) too much information?
- Should foraging stay disabled for blind characters? Its item icons would show through the darkness.
- Maps and the minimap are still readable. Should a blind character be able to use them?
