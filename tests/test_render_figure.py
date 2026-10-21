"""Figures from the game's own models (designs D10, D15): how tools/render_figure.py poses a clip that travels."""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import gen_figures  # noqa: E402
import render_figure  # noqa: E402


class RenderFigureTests(unittest.TestCase):
    def test_a_pinned_root_keeps_its_height_and_loses_its_travel(self):
        # Zombie_StaggerBack's root goes from y -0.05 to -0.68 (back) while its height stays about 0.5.
        tracks = {"Bip01": {"T": [[0, 0.0, -0.05, 0.5], [9600, 0.01, -0.68, 0.48]], "R": [[0, 1, 0, 0, 0]]},
                  "Bip01_Spine": {"T": [[0, 0.1, 0.2, 0.3]]}}
        pinned = render_figure.pinned(tracks)
        self.assertEqual(pinned["Bip01"]["T"], [[0, 0.0, 0.0, 0.5], [9600, 0.0, 0.0, 0.48]])
        self.assertIs(pinned["Bip01"]["R"], tracks["Bip01"]["R"], "its turn stays")
        self.assertIs(pinned["Bip01_Spine"], tracks["Bip01_Spine"], "the other bones stay")
        self.assertEqual(tracks["Bip01"]["T"][1][2], -0.68, "the clip itself is not changed")
        other = {"Bip01_Spine": {}}
        self.assertIs(render_figure.pinned(other), other, "no root: as it was")

    def test_only_the_clips_that_travel_render_pinned(self):
        self.assertEqual(gen_figures.TRAVELLING, {("zombie", "stagger"), ("zombie", "fall")})
        for set_name, pose in gen_figures.TRAVELLING:
            self.assertIn(pose, gen_figures.POSES[set_name])


if __name__ == "__main__":
    unittest.main()
