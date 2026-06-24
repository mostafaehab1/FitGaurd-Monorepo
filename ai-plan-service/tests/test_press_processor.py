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

from exercises.press_processor import PressProcessor
from processor_test_helpers import build_fake_pose_landmarks


THRESHOLDS = {
    "start_angle": 160,
    "bottom_angle": 80,
    "error_hip_sag": 160,
}


class ScriptedPressProcessor(PressProcessor):
    def __init__(self, landmarks, thresholds, script):
        super().__init__(landmarks, thresholds)
        self._script = list(script)
        self._idx = 0

    def calculate_angles(self, w, h):
        self.active_limbs = []
        self.is_bilateral = False
        self.angles = {}
        self.lines = {}

        if not self._script:
            return

        if self._idx >= len(self._script):
            step = self._script[-1]
        else:
            step = self._script[self._idx]
            self._idx += 1

        if "face_visibility" in step:
            self.landmarks.landmark[0].visibility = step["face_visibility"]

        ankle_vis = step.get("ankle_visibility", {})
        if "left" in ankle_vis:
            self.landmarks.landmark[27].visibility = ankle_vis["left"]
        if "right" in ankle_vis:
            self.landmarks.landmark[28].visibility = ankle_vis["right"]

        self.active_limbs = list(step.get("active_limbs", []))
        self.is_bilateral = len(self.active_limbs) == 2
        self.angles.update(step.get("angles", {}))
        self.lines.update(step.get("lines", {}))


class TestPressProcessor(unittest.TestCase):
    def setUp(self):
        self.frame = np.zeros((120, 160, 3), dtype=np.uint8)

    def _make_processor(
        self,
        left_elbow_vis=1.0,
        right_elbow_vis=1.0,
        face_vis=1.0,
        left_ankle_vis=1.0,
        right_ankle_vis=1.0,
    ):
        landmarks = build_fake_pose_landmarks(
            face_vis=face_vis,
            left_elbow_vis=left_elbow_vis,
            right_elbow_vis=right_elbow_vis,
            left_ankle_vis=left_ankle_vis,
            right_ankle_vis=right_ankle_vis,
        )
        return PressProcessor(landmarks, THRESHOLDS)

    def _set_identity_drawers(self, processor):
        processor.draw_skeleton = lambda frame, side="left": frame
        processor.draw_annotations = lambda frame: frame
        processor.draw_feedback = lambda frame: frame

    def test_get_active_limbs_returns_both_when_close_visibility(self):
        processor = self._make_processor(left_elbow_vis=0.90, right_elbow_vis=0.86)
        self.assertEqual(processor.get_active_limbs(), ["left", "right"])

    def test_get_active_limbs_returns_left_when_visibility_gap_large(self):
        processor = self._make_processor(left_elbow_vis=0.95, right_elbow_vis=0.70)
        self.assertEqual(processor.get_active_limbs(), ["left"])

    def test_get_active_limbs_returns_right_when_visibility_gap_large(self):
        processor = self._make_processor(left_elbow_vis=0.70, right_elbow_vis=0.95)
        self.assertEqual(processor.get_active_limbs(), ["right"])

    def test_get_active_limbs_returns_empty_below_threshold(self):
        processor = self._make_processor(left_elbow_vis=0.40, right_elbow_vis=0.50)
        self.assertEqual(processor.get_active_limbs(), [])

    def test_get_active_limbs_handles_invalid_landmarks(self):
        processor = PressProcessor(object(), THRESHOLDS)
        self.assertEqual(processor.get_active_limbs(), [])

    def test_calculate_angles_populates_metrics_and_bilateral_flag(self):
        processor = self._make_processor(left_elbow_vis=0.90, right_elbow_vis=0.86)
        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_limbs, ["left", "right"])
        self.assertTrue(processor.is_bilateral)
        self.assertIn("left", processor.angles)
        self.assertIn("right", processor.angles)
        self.assertIn("left", processor.lines)
        self.assertIn("right", processor.lines)

    def test_calculate_angles_clears_stale_values_when_no_active_limbs(self):
        processor = self._make_processor(left_elbow_vis=0.90, right_elbow_vis=0.86)
        processor.calculate_angles(160, 120)

        processor.landmarks.landmark[13].visibility = 0.2
        processor.landmarks.landmark[14].visibility = 0.2
        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_limbs, [])
        self.assertFalse(processor.is_bilateral)
        self.assertEqual(processor.angles, {})
        self.assertEqual(processor.lines, {})

    def test_get_limb_state_boundaries(self):
        processor = self._make_processor()

        self.assertEqual(processor._get_limb_state(160), "s1")
        self.assertEqual(processor._get_limb_state(170), "s1")
        self.assertEqual(processor._get_limb_state(80), "s3")
        self.assertEqual(processor._get_limb_state(70), "s3")
        self.assertEqual(processor._get_limb_state(110), "s2")

    def test_check_form_marks_incorrect_when_hip_sag_is_low(self):
        processor = self._make_processor()
        processor.active_limbs = ["left"]
        processor.lines = {"left": 120}

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)
        self.assertTrue(processor.display_text[0])

    def test_draw_annotations_no_active_limbs_returns_same_frame(self):
        processor = self._make_processor()
        processor.active_limbs = []

        out = processor.draw_annotations(self.frame.copy())

        self.assertTrue(np.array_equal(out, self.frame))

    def test_draw_annotations_uses_red_when_hip_line_is_bad(self):
        processor = self._make_processor()
        processor.active_limbs = ["left"]
        processor.angles = {"left": 110}
        processor.lines = {"left": 120}
        processor.display_text[0] = True

        with patch.object(processor, "draw_angle_visual", wraps=processor.draw_angle_visual) as draw_mock:
            processor.draw_annotations(self.frame.copy())

        hip_call = draw_mock.call_args_list[1]
        self.assertEqual(hip_call.kwargs.get("color"), processor.COLORS["red"])

    def test_process_returns_early_when_user_not_detected(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[{"active_limbs": []}],
        )
        processor.draw_feedback = lambda frame: frame

        out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)

    def test_process_returns_early_when_face_not_visible(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "lines": {"left": 180},
                    "face_visibility": 0.2,
                    "ankle_visibility": {"left": 1.0},
                }
            ],
        )
        processor.draw_feedback = lambda frame: frame

        with patch.object(processor, "check_form", wraps=processor.check_form) as check_form_mock:
            out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)
        check_form_mock.assert_not_called()

    def test_process_returns_early_when_ankle_not_visible(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 120},
                    "lines": {"left": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 0.2},
                }
            ],
        )
        processor.draw_feedback = lambda frame: frame

        with patch.object(processor, "check_form", wraps=processor.check_form) as check_form_mock:
            out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)
        check_form_mock.assert_not_called()

    def test_process_counts_single_side_rep_after_peak_and_return(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 75},
                    "lines": {"left": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 165},
                    "lines": {"left": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 1)
        self.assertEqual(processor.sub_reps["left"], 1)
        self.assertEqual(sound, "1")

    def test_process_bilateral_rep_uses_min_of_sub_reps(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left", "right"],
                    "angles": {"left": 75, "right": 78},
                    "lines": {"left": 180, "right": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0, "right": 1.0},
                },
                {
                    "active_limbs": ["left", "right"],
                    "angles": {"left": 165, "right": 166},
                    "lines": {"left": 180, "right": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0, "right": 1.0},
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

    def test_process_counts_improper_rep_on_bad_form_finish(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 110},
                    "lines": {"left": 120},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 165},
                    "lines": {"left": 120},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 0)
        self.assertEqual(processor.improper_reps, 1)
        self.assertEqual(sound, "incorrect")

    def test_process_clears_stale_feedback_after_threshold(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 110},
                    "lines": {"left": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
                }
            ],
        )
        self._set_identity_drawers(processor)

        processor.display_text[1] = True
        processor.count_frames[1] = 51

        processor.process(self.frame.copy())

        self.assertFalse(processor.display_text[1])
        self.assertEqual(processor.count_frames[1], 0)

    def test_process_updates_state_history(self):
        processor = ScriptedPressProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 110},
                    "lines": {"left": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
                },
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 75},
                    "lines": {"left": 180},
                    "face_visibility": 1.0,
                    "ankle_visibility": {"left": 1.0},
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
