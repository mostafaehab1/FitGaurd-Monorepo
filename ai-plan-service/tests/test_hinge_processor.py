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

from exercises.hinge_processor import HingeProcessor
from processor_test_helpers import build_fake_pose_landmarks


THRESHOLDS = {
    "start_angle": 160,
    "depth_angle": 110,
    "max_torso_lean": 85,
}


class ScriptedHingeProcessor(HingeProcessor):
    def __init__(self, landmarks, thresholds, script):
        super().__init__(landmarks, thresholds)
        self._script = list(script)
        self._idx = 0

    def calculate_angles(self, w, h):
        self.is_bilateral = False
        self.angles = {}
        self.leans = {}

        if not self._script:
            self.active_limbs = []
            return

        if self._idx >= len(self._script):
            step = self._script[-1]
        else:
            step = self._script[self._idx]
            self._idx += 1

        if "face_visibility" in step:
            self.landmarks.landmark[0].visibility = step["face_visibility"]

        self.active_limbs = list(step.get("active_limbs", []))
        self.angles.update(step.get("angles", {}))
        self.leans.update(step.get("leans", {}))


class TestHingeProcessor(unittest.TestCase):
    def setUp(self):
        self.frame = np.zeros((120, 160, 3), dtype=np.uint8)

    def _make_processor(self, left_hip_vis=1.0, right_hip_vis=1.0, face_vis=1.0):
        landmarks = build_fake_pose_landmarks(
            face_vis=face_vis,
            left_hip_vis=left_hip_vis,
            right_hip_vis=right_hip_vis,
        )
        return HingeProcessor(landmarks, THRESHOLDS)

    def _set_identity_drawers(self, processor):
        processor.draw_skeleton = lambda frame, side="left": frame
        processor.draw_annotations = lambda frame: frame
        processor.draw_feedback = lambda frame: frame

    def test_get_active_limbs_returns_left_when_left_more_visible(self):
        processor = self._make_processor(left_hip_vis=0.95, right_hip_vis=0.70)
        self.assertEqual(processor.get_active_limbs(), ["left"])

    def test_get_active_limbs_returns_right_when_right_more_visible(self):
        processor = self._make_processor(left_hip_vis=0.70, right_hip_vis=0.95)
        self.assertEqual(processor.get_active_limbs(), ["right"])

    def test_get_active_limbs_returns_empty_when_below_threshold(self):
        processor = self._make_processor(left_hip_vis=0.40, right_hip_vis=0.50)
        self.assertEqual(processor.get_active_limbs(), [])

    def test_get_active_limbs_handles_invalid_landmarks(self):
        processor = HingeProcessor(object(), THRESHOLDS)
        self.assertEqual(processor.get_active_limbs(), [])

    def test_calculate_angles_populates_angle_and_lean(self):
        processor = self._make_processor(left_hip_vis=0.95, right_hip_vis=0.70)
        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_limbs, ["left"])
        self.assertIn("left", processor.angles)
        self.assertIn("left", processor.leans)
        self.assertFalse(processor.is_bilateral)

    def test_calculate_angles_clears_stale_values_when_no_active_limbs(self):
        processor = self._make_processor(left_hip_vis=0.95, right_hip_vis=0.70)
        processor.calculate_angles(160, 120)
        self.assertTrue(processor.angles)

        processor.landmarks.landmark[23].visibility = 0.2
        processor.landmarks.landmark[24].visibility = 0.2
        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_limbs, [])
        self.assertEqual(processor.angles, {})
        self.assertEqual(processor.leans, {})

    def test_get_limb_state_boundaries(self):
        processor = self._make_processor()

        self.assertEqual(processor._get_limb_state(160), "s1")
        self.assertEqual(processor._get_limb_state(175), "s1")
        self.assertEqual(processor._get_limb_state(110), "s3")
        self.assertEqual(processor._get_limb_state(90), "s3")
        self.assertEqual(processor._get_limb_state(130), "s2")

    def test_check_form_no_active_limbs_no_mutation(self):
        processor = self._make_processor()
        processor.active_limbs = []

        processor.check_form()

        self.assertFalse(processor.incorrect_posture)
        self.assertFalse(processor.display_text[0])

    def test_check_form_skips_when_state_is_s1(self):
        processor = self._make_processor()
        processor.current_state = "s1"
        processor.active_limbs = ["left"]
        processor.leans = {"left": 5}

        processor.check_form()

        self.assertFalse(processor.incorrect_posture)
        self.assertFalse(processor.display_text[0])

    def test_check_form_marks_incorrect_for_excessive_lean(self):
        processor = self._make_processor()
        processor.current_state = "s2"
        processor.active_limbs = ["left"]
        processor.leans = {"left": 5}

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)
        self.assertTrue(processor.display_text[0])

    def test_draw_annotations_no_active_limbs_returns_same_frame(self):
        processor = self._make_processor()
        processor.active_limbs = []

        out = processor.draw_annotations(self.frame.copy())

        self.assertTrue(np.array_equal(out, self.frame))

    def test_draw_annotations_colors_lean_error_in_red(self):
        processor = self._make_processor()
        processor.active_limbs = ["left"]
        processor.angles = {"left": 120}
        processor.leans = {"left": 10}
        processor.display_text[0] = True

        with patch.object(processor, "draw_angle_visual", wraps=processor.draw_angle_visual) as draw_mock:
            processor.draw_annotations(self.frame.copy())

        self.assertEqual(draw_mock.call_count, 2)
        shoulder_call = draw_mock.call_args_list[1]
        self.assertTrue(shoulder_call.kwargs.get("draw_vertical"))
        self.assertEqual(shoulder_call.kwargs.get("color"), processor.COLORS["red"])

    def test_process_returns_early_when_user_not_detected(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(),
            THRESHOLDS,
            script=[{"active_limbs": []}],
        )
        processor.draw_feedback = lambda frame: frame

        out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)
        self.assertEqual(processor.reps, 0)

    def test_process_returns_early_when_face_not_visible(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {
                    "active_limbs": ["left"],
                    "angles": {"left": 130},
                    "leans": {"left": 100},
                    "face_visibility": 0.2,
                }
            ],
        )
        processor.draw_feedback = lambda frame: frame

        with patch.object(processor, "check_form", wraps=processor.check_form) as check_form_mock:
            out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)
        check_form_mock.assert_not_called()

    def test_process_counts_rep_after_peak_and_return(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {"active_limbs": ["left"], "angles": {"left": 100}, "leans": {"left": 100}},
                {"active_limbs": ["left"], "angles": {"left": 165}, "leans": {"left": 100}},
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.sub_reps["left"], 1)
        self.assertEqual(processor.reps, 1)
        self.assertEqual(sound, "1")

    def test_process_counts_improper_rep_for_bad_form_finish(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {"active_limbs": ["left"], "angles": {"left": 130}, "leans": {"left": 0}},
                {"active_limbs": ["left"], "angles": {"left": 165}, "leans": {"left": 0}},
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 0)
        self.assertEqual(processor.improper_reps, 1)
        self.assertEqual(sound, "incorrect")

    def test_process_sets_go_lower_feedback_on_s2_to_s1_transition(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[
                {"active_limbs": ["left"], "angles": {"left": 130}, "leans": {"left": 100}},
                {"active_limbs": ["left"], "angles": {"left": 165}, "leans": {"left": 100}},
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        processor.process(self.frame.copy())

        self.assertTrue(processor.display_text[4])

    def test_process_clears_stale_feedback_after_threshold(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[{"active_limbs": ["left"], "angles": {"left": 130}, "leans": {"left": 100}}],
        )
        self._set_identity_drawers(processor)
        processor.display_text[1] = True
        processor.count_frames[1] = 51

        processor.process(self.frame.copy())

        self.assertFalse(processor.display_text[1])
        self.assertEqual(processor.count_frames[1], 0)

    def test_process_increments_feedback_counter_when_flag_active(self):
        processor = ScriptedHingeProcessor(
            build_fake_pose_landmarks(face_vis=1.0),
            THRESHOLDS,
            script=[{"active_limbs": ["left"], "angles": {"left": 130}, "leans": {"left": 0}}],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())

        self.assertTrue(processor.display_text[0])
        self.assertEqual(processor.count_frames[0], 1)


if __name__ == "__main__":
    unittest.main()
