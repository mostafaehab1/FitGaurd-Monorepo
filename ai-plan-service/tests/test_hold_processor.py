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

from exercises.hold_processor import HoldProcessor
from processor_test_helpers import build_fake_pose_landmarks


class ScriptedHoldProcessor(HoldProcessor):
    def __init__(self, landmarks, thresholds, script):
        super().__init__(landmarks, thresholds)
        self._script = list(script)
        self._idx = 0
        self._step = {}

    def calculate_angles(self, w, h):
        self.angles = {}
        self.lines = {}
        self.hip_flex = {}

        if not self._script:
            self.active_limbs = []
            self._step = {}
            return

        if self._idx >= len(self._script):
            self._step = self._script[-1]
        else:
            self._step = self._script[self._idx]
            self._idx += 1

        self.active_limbs = list(self._step.get("active_limbs", []))
        self.angles.update(self._step.get("angles", {}))
        self.lines.update(self._step.get("lines", {}))
        self.hip_flex.update(self._step.get("hip_flex", {}))

    def check_form(self):
        self.incorrect_posture = bool(self._step.get("incorrect_posture", False))
        self.wrong_orientation = bool(self._step.get("wrong_orientation", False))
        for idx in self._step.get("display_flags", []):
            self.display_text[idx] = True


class TestHoldProcessor(unittest.TestCase):
    def setUp(self):
        self.frame = np.zeros((120, 160, 3), dtype=np.uint8)

    def _make_processor(
        self,
        thresholds,
        left_shoulder_vis=1.0,
        right_shoulder_vis=1.0,
    ):
        landmarks = build_fake_pose_landmarks(
            left_shoulder_vis=left_shoulder_vis,
            right_shoulder_vis=right_shoulder_vis,
        )
        return HoldProcessor(landmarks, thresholds)

    def _set_identity_drawers(self, processor):
        processor.draw_skeleton = lambda frame, side="left": frame
        processor.draw_annotations = lambda frame: frame
        processor.draw_feedback = lambda frame: frame

    def test_get_active_limbs_prefers_left_when_left_more_visible(self):
        processor = self._make_processor({"target_angle": 180}, left_shoulder_vis=0.95, right_shoulder_vis=0.7)
        self.assertEqual(processor.get_active_limbs(), ["left"])

    def test_get_active_limbs_prefers_right_when_right_more_visible(self):
        processor = self._make_processor({"target_angle": 180}, left_shoulder_vis=0.7, right_shoulder_vis=0.95)
        self.assertEqual(processor.get_active_limbs(), ["right"])

    def test_get_active_limbs_returns_empty_below_threshold(self):
        processor = self._make_processor({"target_angle": 180}, left_shoulder_vis=0.3, right_shoulder_vis=0.4)
        self.assertEqual(processor.get_active_limbs(), [])

    def test_get_active_limbs_exception_fallback_to_left(self):
        processor = HoldProcessor(object(), {"target_angle": 180})
        self.assertEqual(processor.get_active_limbs(), ["left"])

    def test_calculate_angles_populates_metrics(self):
        processor = self._make_processor({"target_angle": 180}, left_shoulder_vis=0.95, right_shoulder_vis=0.7)
        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_limbs, ["left"])
        self.assertIn("left", processor.lines)
        self.assertIn("left", processor.angles)
        self.assertIn("left", processor.hip_flex)

    def test_get_state_and_limb_state_return_hold(self):
        processor = self._make_processor({"target_angle": 180})
        self.assertEqual(processor.get_state(), "hold")
        self.assertEqual(processor._get_limb_state(123), "hold")

    def test_check_form_target_180_wrong_orientation(self):
        processor = self._make_processor({"target_angle": 180, "tolerance": 15})
        processor.active_limbs = ["left"]
        processor.lines = {"left": 180}

        # Force shoulder/ankle vertical separation to exceed threshold.
        processor.landmarks.landmark[11].y = 0.10
        processor.landmarks.landmark[27].y = 0.90

        processor.check_form()

        self.assertTrue(processor.wrong_orientation)
        self.assertTrue(processor.display_text[2])
        self.assertFalse(processor.incorrect_posture)

    def test_check_form_target_90_wrong_orientation(self):
        processor = self._make_processor({"target_angle": 90, "tolerance": 15})
        processor.active_limbs = ["left"]
        processor.angles = {"left": 90}

        processor.landmarks.landmark[23].y = 0.50
        processor.landmarks.landmark[25].y = 0.85

        processor.check_form()

        self.assertTrue(processor.wrong_orientation)
        self.assertTrue(processor.display_text[2])

    def test_check_form_target_180_marks_incorrect_when_metric_outside_tolerance(self):
        processor = self._make_processor({"target_angle": 180, "tolerance": 15})
        processor.active_limbs = ["left"]
        processor.lines = {"left": 120}

        # Keep orientation valid to test metric branch.
        processor.landmarks.landmark[11].y = 0.50
        processor.landmarks.landmark[27].y = 0.70

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)
        self.assertTrue(processor.display_text[0])

    def test_check_form_target_90_uses_knee_angle_metric(self):
        processor = self._make_processor({"target_angle": 90, "tolerance": 5})
        processor.active_limbs = ["left"]
        processor.lines = {"left": 90}
        processor.angles = {"left": 70}

        # Keep orientation valid for wall sit branch.
        processor.landmarks.landmark[23].y = 0.50
        processor.landmarks.landmark[25].y = 0.65

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)

    def test_check_form_target_150_uses_hip_flex_metric(self):
        processor = self._make_processor({"target_angle": 150, "tolerance": 5})
        processor.active_limbs = ["left"]
        processor.lines = {"left": 180}
        processor.hip_flex = {"left": 120}

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)

    def test_draw_feedback_expands_frame_width(self):
        processor = self._make_processor({"target_angle": 180, "tolerance": 15})
        out = processor.draw_feedback(self.frame.copy())
        self.assertEqual(out.shape, (120, 460, 3))

    def test_draw_annotations_uses_yellow_when_wrong_orientation(self):
        processor = self._make_processor({"target_angle": 180, "tolerance": 15})
        processor.active_limbs = ["left"]
        processor.lines = {"left": 180}
        processor.angles = {"left": 90}
        processor.wrong_orientation = True

        with patch.object(processor, "draw_angle_visual", wraps=processor.draw_angle_visual) as draw_mock:
            processor.draw_annotations(self.frame.copy())

        call = draw_mock.call_args_list[0]
        self.assertEqual(call.kwargs.get("color"), processor.COLORS["yellow"])

    def test_process_returns_combined_frame_when_user_not_detected(self):
        processor = self._make_processor(
            {"target_angle": 180, "tolerance": 15},
            left_shoulder_vis=0.2,
            right_shoulder_vis=0.2,
        )

        out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, (120, 460, 3))
        self.assertIsNone(sound)

    def test_process_wrong_orientation_pauses_hold_without_time_increment(self):
        processor = ScriptedHoldProcessor(
            build_fake_pose_landmarks(),
            {"target_angle": 180, "tolerance": 15},
            script=[
                {
                    "active_limbs": ["left"],
                    "lines": {"left": 180},
                    "angles": {"left": 90},
                    "wrong_orientation": True,
                    "display_flags": [2],
                }
            ],
        )
        processor.time_per_frame = 1
        self._set_identity_drawers(processor)

        _, sound = processor.process(self.frame.copy())

        self.assertIsNone(sound)
        self.assertFalse(processor.is_holding)
        self.assertEqual(processor.total_good_time, 0)
        self.assertEqual(processor.total_bad_time, 0)

    def test_process_incorrect_posture_increments_bad_time(self):
        processor = ScriptedHoldProcessor(
            build_fake_pose_landmarks(),
            {"target_angle": 180, "tolerance": 15},
            script=[
                {
                    "active_limbs": ["left"],
                    "lines": {"left": 120},
                    "angles": {"left": 90},
                    "incorrect_posture": True,
                    "display_flags": [0],
                }
            ],
        )
        processor.time_per_frame = 1
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())

        self.assertFalse(processor.is_holding)
        self.assertEqual(processor.total_bad_time, 1)
        self.assertEqual(processor.improper_reps, 1)

    def test_process_good_form_increments_good_time_and_reps(self):
        processor = ScriptedHoldProcessor(
            build_fake_pose_landmarks(),
            {"target_angle": 180, "tolerance": 15},
            script=[{"active_limbs": ["left"], "lines": {"left": 180}, "angles": {"left": 90}}],
        )
        processor.time_per_frame = 1
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())

        self.assertTrue(processor.is_holding)
        self.assertEqual(processor.total_good_time, 1)
        self.assertEqual(processor.reps, 1)

    def test_process_clears_stale_feedback_after_threshold(self):
        processor = ScriptedHoldProcessor(
            build_fake_pose_landmarks(),
            {"target_angle": 180, "tolerance": 15},
            script=[{"active_limbs": ["left"], "lines": {"left": 180}, "angles": {"left": 90}}],
        )
        self._set_identity_drawers(processor)

        processor.display_text[1] = True
        processor.count_frames[1] = 51

        processor.process(self.frame.copy())

        self.assertFalse(processor.display_text[1])
        self.assertEqual(processor.count_frames[1], 0)

    def test_process_increments_feedback_counter_for_active_display_flag(self):
        processor = ScriptedHoldProcessor(
            build_fake_pose_landmarks(),
            {"target_angle": 180, "tolerance": 15},
            script=[
                {
                    "active_limbs": ["left"],
                    "lines": {"left": 180},
                    "angles": {"left": 90},
                    "wrong_orientation": True,
                    "display_flags": [2],
                }
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())

        self.assertTrue(processor.display_text[2])
        self.assertEqual(processor.count_frames[2], 1)


if __name__ == "__main__":
    unittest.main()
