"""The player's own look (design D11): how tools/gen_looks.py sorts the game's clothes, hair and masks into layers."""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import gen_looks  # noqa: E402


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
            self.assertTrue(a[2] <= width and a[3] <= height)
            for b in boxes[i + 1:]:
                self.assertFalse(a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3], (a, b))

    def test_frames_follow_the_order_the_mod_reads_them_in(self):
        keys = gen_looks.frame_keys(gen_looks.RENDERED)
        self.assertEqual(keys[0], ("stand", 1, 1))
        self.assertEqual(keys[2], ("stand", 3, 1), "a pose held still has all eight facings")
        self.assertEqual(keys[8], ("walk", 1, 1), "after standing's eight")
        self.assertEqual(keys[8 + 8], ("walk", 2, 1))
        self.assertEqual(len(keys), sum((8 if len(p) == 1 else 5) * len(p) for _, p in gen_looks.POSES.values()))


if __name__ == "__main__":
    unittest.main()
