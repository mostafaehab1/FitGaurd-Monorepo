import sys
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parents[1]
TESTS_DIR = Path(__file__).resolve().parent

if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))
if str(TESTS_DIR) not in sys.path:
    sys.path.insert(0, str(TESTS_DIR))

from exercises.squat_processor import SquatProcessor
from processor_test_helpers import build_fake_pose_landmarks


THRESHOLDS = {
    "start_angle": 150,
    "depth_angle": 75,
    "error_back_lean": 50,
    "error_knee_valgus": 0.85,
}


class ScriptedSquatProcessor(SquatProcessor):
    def __init__(self, landmarks, thresholds, script):
        super().__init__(landmarks, thresholds)
        self._script = list(script)
        self._idx = 0

    def calculate_angles(self, w, h):
        self.active_limbs = []
        self.is_bilateral = False
        self.angles = {}
        self.leans = {}
        self.knee_dist_x = 0
        self.ankle_dist_x = 0

        if not self._script:
            return

        if self._idx >= len(self._script):
            step = self._script[-1]
        else:
            step = self._script[self._idx]
            self._idx += 1

        self.active_limbs = list(step.get("active_limbs", []))
        self.is_bilateral = bool(step.get("is_bilateral", len(self.active_limbs) == 2))
        self.angles.update(step.get("angles", {}))
        self.leans.update(step.get("leans", {}))
        self.knee_dist_x = step.get("knee_dist_x", 0)
        self.ankle_dist_x = step.get("ankle_dist_x", 0)


class TestSquatProcessor(unittest.TestCase):
    def setUp(self):
        self.frame = np.zeros((120, 160, 3), dtype=np.uint8)

    def _make_processor(self, left_knee_vis=1.0, right_knee_vis=1.0):
        landmarks = build_fake_pose_landmarks(
            left_knee_vis=left_knee_vis,
            right_knee_vis=right_knee_vis,
        )
        return SquatProcessor(landmarks, THRESHOLDS)

    def _set_identity_drawers(self, processor):
        processor.draw_skeleton = lambda frame, side="left": frame
        processor.draw_annotations = lambda frame: frame
        processor.draw_feedback = lambda frame: frame

    def test_get_active_limbs_returns_both_when_visibility_gap_small(self):
        processor = self._make_processor(left_knee_vis=0.90, right_knee_vis=0.85)
        self.assertEqual(processor.get_active_limbs(), ["left", "right"])

    def test_get_active_limbs_returns_dominant_side_when_gap_large(self):
        processor = self._make_processor(left_knee_vis=0.95, right_knee_vis=0.70)
        self.assertEqual(processor.get_active_limbs(), ["left"])

    def test_get_active_limbs_returns_side_even_if_below_threshold(self):
        processor = self._make_processor(left_knee_vis=0.40, right_knee_vis=0.50)
        self.assertEqual(processor.get_active_limbs(), ["right"])

    def test_get_active_limbs_exception_fallback_left(self):
        processor = SquatProcessor(object(), THRESHOLDS)
        self.assertEqual(processor.get_active_limbs(), ["left"])

    def test_calculate_angles_populates_metrics_and_bilateral_distances(self):
        processor = self._make_processor(left_knee_vis=0.90, right_knee_vis=0.85)
        processor.calculate_angles(160, 120)

        self.assertTrue(processor.is_bilateral)
        self.assertIn("left", processor.angles)
        self.assertIn("right", processor.angles)
        self.assertIn("left", processor.leans)
        self.assertIn("right", processor.leans)
        self.assertGreaterEqual(processor.knee_dist_x, 0)
        self.assertGreaterEqual(processor.ankle_dist_x, 0)

    def test_get_limb_state_boundaries(self):
        processor = self._make_processor()

        self.assertEqual(processor._get_limb_state(150), "s1")
        self.assertEqual(processor._get_limb_state(170), "s1")
        self.assertEqual(processor._get_limb_state(75), "s3")
        self.assertEqual(processor._get_limb_state(60), "s3")
        self.assertEqual(processor._get_limb_state(120), "s2")

    def test_check_form_bilateral_detects_knee_valgus(self):
        processor = self._make_processor()
        processor.is_bilateral = True
        processor.knee_dist_x = 10
        processor.ankle_dist_x = 20

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)
        self.assertTrue(processor.display_text[2])

    def test_check_form_bilateral_handles_zero_ankle_distance(self):
        processor = self._make_processor()
        processor.is_bilateral = True
        processor.knee_dist_x = 10
        processor.ankle_dist_x = 0

        processor.check_form()

        self.assertFalse(processor.incorrect_posture)

    def test_check_form_single_side_detects_excessive_lean(self):
        processor = self._make_processor()
        processor.is_bilateral = False
        processor.active_limbs = ["left"]
        processor.leans = {"left": 100}

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)
        self.assertTrue(processor.display_text[0])

    def test_draw_annotations_no_active_limbs_returns_same_frame(self):
        processor = self._make_processor()
        processor.active_limbs = []

        out = processor.draw_annotations(self.frame.copy())

        self.assertTrue(np.array_equal(out, self.frame))

    def test_draw_annotations_single_side_lean_error_is_red(self):
        processor = self._make_processor()
        processor.active_limbs = ["left"]
        processor.is_bilateral = False
        processor.angles = {"left": 110}
        processor.leans = {"left": 100}
        processor.display_text[0] = True

        with patch.object(processor, "draw_angle_visual", wraps=processor.draw_angle_visual) as draw_mock:
            processor.draw_annotations(self.frame.copy())

        self.assertEqual(draw_mock.call_count, 2)
        hip_call = draw_mock.call_args_list[1]
        self.assertTrue(hip_call.kwargs.get("draw_vertical"))
        self.assertEqual(hip_call.kwargs.get("color"), processor.COLORS["red"])

    def test_process_counts_single_side_rep_after_peak_and_return(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 70},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 160},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.sub_reps["left"], 1)
        self.assertEqual(processor.reps, 1)
        self.assertEqual(sound, "1")

    def test_process_bilateral_rep_uses_min_sub_reps(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left", "right"],
                    "angles": {"left": 70, "right": 72},
                    "leans": {"left": 150, "right": 150},
                    "is_bilateral": True,
                    "knee_dist_x": 30,
                    "ankle_dist_x": 30,
                },
                {
                    "active_limbs": ["left", "right"],
                    "angles": {"left": 160, "right": 162},
                    "leans": {"left": 150, "right": 150},
                    "is_bilateral": True,
                    "knee_dist_x": 30,
                    "ankle_dist_x": 30,
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertTrue(processor.is_bilateral)
        self.assertEqual(processor.sub_reps["left"], 1)
        self.assertEqual(processor.sub_reps["right"], 1)
        self.assertEqual(processor.reps, 1)
        self.assertEqual(sound, "1")

    def test_process_sets_good_depth_feedback_at_s3(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 70},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                }
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())

        self.assertTrue(processor.display_text[1])

    def test_process_sets_go_lower_feedback_on_s2_to_s1_without_peak(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 160},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        processor.process(self.frame.copy())

        self.assertTrue(processor.display_text[4])

    def test_process_does_not_count_setup_motion_as_improper_rep(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "leans": {"left": 100},
                    "is_bilateral": False,
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 160},
                    "leans": {"left": 100},
                    "is_bilateral": False,
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 0)
        self.assertEqual(processor.improper_reps, 0)
        self.assertIsNone(sound)

    def test_process_counts_improper_rep_after_start_position_then_failed_rep(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 160},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "leans": {"left": 100},
                    "is_bilateral": False,
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 160},
                    "leans": {"left": 100},
                    "is_bilateral": False,
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 0)
        self.assertEqual(processor.improper_reps, 1)
        self.assertEqual(sound, "incorrect")

    def test_process_handles_empty_active_limbs_and_defaults_global_state(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[{"active_limbs": [], "angles": {}, "leans": {}, "is_bilateral": False}],
        )
        self._set_identity_drawers(processor)

        _, sound = processor.process(self.frame.copy())

        self.assertIsNone(sound)
        self.assertEqual(processor.current_state, "s1")

    def test_process_clears_stale_feedback_after_threshold(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                }
            ],
        )
        self._set_identity_drawers(processor)

        processor.display_text[2] = True
        processor.count_frames[2] = 51

        processor.process(self.frame.copy())

        self.assertFalse(processor.display_text[2])
        self.assertEqual(processor.count_frames[2], 0)

    def test_process_updates_prev_and_current_state(self):
        processor = ScriptedSquatProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 70},
                    "leans": {"left": 150},
                    "is_bilateral": False,
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        self.assertIsNone(processor.prev_state)
        self.assertEqual(processor.current_state, "s2")

        processor.process(self.frame.copy())
        self.assertEqual(processor.prev_state, "s2")
        self.assertEqual(processor.current_state, "s3")


if __name__ == "__main__":
    unittest.main()
