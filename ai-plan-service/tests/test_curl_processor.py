import sys
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from exercises.curl_processor import CurlProcessor


THRESHOLDS = {
    "down_angle": 120,
    "up_angle": 90,
    "error_elbow_drift": 40,
}


class FakeLandmark:
    def __init__(self, x=0.5, y=0.5, visibility=1.0):
        self.x = x
        self.y = y
        self.visibility = visibility


class FakeLandmarkContainer:
    def __init__(self, points):
        self.landmark = points


def build_fake_pose_landmarks(face_vis=1.0, left_shoulder_vis=1.0, right_shoulder_vis=1.0):
    points = [FakeLandmark() for _ in range(33)]

    # Face landmark used by process() validation.
    points[0] = FakeLandmark(0.5, 0.15, face_vis)

    # Left side chain.
    points[11] = FakeLandmark(0.35, 0.25, left_shoulder_vis)
    points[13] = FakeLandmark(0.34, 0.42, left_shoulder_vis)
    points[15] = FakeLandmark(0.33, 0.60, left_shoulder_vis)
    points[23] = FakeLandmark(0.36, 0.55, left_shoulder_vis)
    points[25] = FakeLandmark(0.37, 0.72, left_shoulder_vis)
    points[27] = FakeLandmark(0.38, 0.88, left_shoulder_vis)
    points[31] = FakeLandmark(0.40, 0.95, left_shoulder_vis)

    # Right side chain.
    points[12] = FakeLandmark(0.65, 0.25, right_shoulder_vis)
    points[14] = FakeLandmark(0.66, 0.42, right_shoulder_vis)
    points[16] = FakeLandmark(0.67, 0.60, right_shoulder_vis)
    points[24] = FakeLandmark(0.64, 0.55, right_shoulder_vis)
    points[26] = FakeLandmark(0.63, 0.72, right_shoulder_vis)
    points[28] = FakeLandmark(0.62, 0.88, right_shoulder_vis)
    points[32] = FakeLandmark(0.60, 0.95, right_shoulder_vis)

    return FakeLandmarkContainer(points)


class ScriptedCurlProcessor(CurlProcessor):
    def __init__(self, landmarks, thresholds, script):
        super().__init__(landmarks, thresholds)
        self._script = list(script)
        self._idx = 0

    def calculate_angles(self, w, h):
        if not self._script:
            self.active_arms = []
            self.is_bilateral = False
            self.angles = {}
            self.drifts = {}
            return

        if self._idx >= len(self._script):
            step = self._script[-1]
        else:
            step = self._script[self._idx]
            self._idx += 1

        if "face_visibility" in step:
            self.landmarks.landmark[0].visibility = step["face_visibility"]

        self.active_arms = list(step.get("active_arms", []))
        self.is_bilateral = len(self.active_arms) == 2
        self.angles = dict(step.get("angles", {}))
        self.drifts = dict(step.get("drifts", {}))


class TestCurlProcessor(unittest.TestCase):
    def setUp(self):
        self.frame = np.zeros((120, 160, 3), dtype=np.uint8)

    def _make_processor(self, face_vis=1.0, left_shoulder_vis=1.0, right_shoulder_vis=1.0):
        landmarks = build_fake_pose_landmarks(
            face_vis=face_vis,
            left_shoulder_vis=left_shoulder_vis,
            right_shoulder_vis=right_shoulder_vis,
        )
        return CurlProcessor(landmarks, THRESHOLDS)

    def _set_identity_drawers(self, processor):
        processor.draw_skeleton = lambda frame, side="left": frame
        processor.draw_annotations = lambda frame: frame
        processor.draw_feedback = lambda frame: frame

    def test_get_active_arms_returns_both(self):
        processor = self._make_processor(left_shoulder_vis=0.90, right_shoulder_vis=0.95)

        active = processor.get_active_arms()

        self.assertEqual(active, ["left", "right"])

    def test_get_active_arms_returns_left_only(self):
        processor = self._make_processor(left_shoulder_vis=0.90, right_shoulder_vis=0.30)

        active = processor.get_active_arms()

        self.assertEqual(active, ["left"])

    def test_get_active_arms_returns_right_only(self):
        processor = self._make_processor(left_shoulder_vis=0.30, right_shoulder_vis=0.90)

        active = processor.get_active_arms()

        self.assertEqual(active, ["right"])

    def test_get_active_arms_returns_empty_below_threshold(self):
        processor = self._make_processor(left_shoulder_vis=0.50, right_shoulder_vis=0.60)

        active = processor.get_active_arms()

        self.assertEqual(active, [])

    def test_get_active_arms_handles_invalid_landmark_object(self):
        processor = CurlProcessor(landmarks=object(), thresholds=THRESHOLDS)

        active = processor.get_active_arms()

        self.assertEqual(active, [])

    def test_calculate_angles_populates_metrics_and_bilateral_flag(self):
        processor = self._make_processor(left_shoulder_vis=0.95, right_shoulder_vis=0.95)

        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_arms, ["left", "right"])
        self.assertTrue(processor.is_bilateral)
        self.assertIn("left", processor.angles)
        self.assertIn("right", processor.angles)
        self.assertIn("left", processor.drifts)
        self.assertIn("right", processor.drifts)

    def test_calculate_angles_resets_stale_values_when_arms_disappear(self):
        processor = self._make_processor(left_shoulder_vis=0.95, right_shoulder_vis=0.95)

        processor.calculate_angles(160, 120)
        self.assertTrue(processor.is_bilateral)
        self.assertTrue(processor.angles)

        processor.landmarks.landmark[11].visibility = 0.2
        processor.landmarks.landmark[12].visibility = 0.2
        processor.calculate_angles(160, 120)

        self.assertEqual(processor.active_arms, [])
        self.assertFalse(processor.is_bilateral)
        self.assertEqual(processor.angles, {})
        self.assertEqual(processor.drifts, {})

    def test_get_limb_state_all_boundaries(self):
        processor = self._make_processor()

        self.assertEqual(processor._get_limb_state(120), "s1")
        self.assertEqual(processor._get_limb_state(140), "s1")
        self.assertEqual(processor._get_limb_state(90), "s3")
        self.assertEqual(processor._get_limb_state(70), "s3")
        self.assertEqual(processor._get_limb_state(100), "s2")

    def test_get_state_returns_current_state(self):
        processor = self._make_processor()
        processor.current_state = "s2"

        self.assertEqual(processor.get_state(), "s2")

    def test_check_form_no_active_arms_does_not_mutate_flags(self):
        processor = self._make_processor()
        processor.active_arms = []

        processor.check_form()

        self.assertFalse(processor.incorrect_posture)
        self.assertFalse(processor.display_text[0])

    def test_check_form_marks_incorrect_when_drift_exceeds_threshold(self):
        processor = self._make_processor()
        processor.active_arms = ["left"]
        processor.drifts = {"left": 50}

        processor.check_form()

        self.assertTrue(processor.incorrect_posture)
        self.assertTrue(processor.display_text[0])

    def test_check_form_drift_at_threshold_is_not_incorrect(self):
        processor = self._make_processor()
        processor.active_arms = ["left"]
        processor.drifts = {"left": THRESHOLDS["error_elbow_drift"]}

        processor.check_form()

        self.assertFalse(processor.incorrect_posture)
        self.assertFalse(processor.display_text[0])

    def test_draw_annotations_no_active_arms_returns_same_frame(self):
        processor = self._make_processor()
        processor.active_arms = []

        out = processor.draw_annotations(self.frame.copy())

        self.assertTrue(np.array_equal(out, self.frame))

    def test_draw_annotations_colors_drift_error_in_red(self):
        processor = self._make_processor()
        processor.active_arms = ["left"]
        processor.angles = {"left": 100}
        processor.drifts = {"left": 60}
        processor.display_text[0] = True

        with patch.object(processor, "draw_angle_visual", wraps=processor.draw_angle_visual) as draw_angle_mock:
            processor.draw_annotations(self.frame.copy())

        self.assertEqual(draw_angle_mock.call_count, 2)
        shoulder_call = draw_angle_mock.call_args_list[1]
        self.assertTrue(shoulder_call.kwargs.get("draw_vertical"))
        self.assertEqual(shoulder_call.kwargs.get("color"), processor.COLORS["red"])

    def test_process_returns_early_when_user_not_detected(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(),
            thresholds=THRESHOLDS,
            script=[{"active_arms": []}],
        )
        processor.draw_feedback = lambda frame: frame

        out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)
        self.assertEqual(processor.reps, 0)
        self.assertIsNone(processor.current_state)

    def test_process_returns_early_when_face_not_visible(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 100},
                    "drifts": {"left": 10},
                    "face_visibility": 0.2,
                }
            ],
        )
        processor.draw_feedback = lambda frame: frame

        with patch.object(processor, "check_form", wraps=processor.check_form) as check_form_mock:
            out, sound = processor.process(self.frame.copy())

        self.assertEqual(out.shape, self.frame.shape)
        self.assertIsNone(sound)
        self.assertEqual(processor.reps, 0)
        check_form_mock.assert_not_called()

    def test_process_counts_single_arm_rep_after_peak_and_return(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 80},   # s3
                    "drifts": {"left": 10},
                },
                {
                    "active_arms": ["left"],
                    "angles": {"left": 130},  # s1
                    "drifts": {"left": 10},
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.sub_reps["left"], 1)
        self.assertEqual(processor.reps, 1)
        self.assertEqual(processor.improper_reps, 0)
        self.assertEqual(sound, "1")
        self.assertEqual(processor.prev_state, "s3")
        self.assertEqual(processor.current_state, "s1")

    def test_process_bilateral_rep_uses_min_sub_rep_count(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left", "right"],
                    "angles": {"left": 80, "right": 85},   # both s3
                    "drifts": {"left": 10, "right": 12},
                },
                {
                    "active_arms": ["left", "right"],
                    "angles": {"left": 130, "right": 125},  # both s1
                    "drifts": {"left": 10, "right": 12},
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

    def test_process_does_not_count_correct_rep_if_posture_is_bad(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 80},   # s3
                    "drifts": {"left": 55},   # incorrect
                },
                {
                    "active_arms": ["left"],
                    "angles": {"left": 130},  # s1
                    "drifts": {"left": 55},   # incorrect
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 0)
        self.assertEqual(processor.improper_reps, 1)
        self.assertEqual(sound, "incorrect")

    def test_process_counts_improper_rep_on_s2_to_s1_with_bad_form(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 100},  # s2
                    "drifts": {"left": 52},   # incorrect
                },
                {
                    "active_arms": ["left"],
                    "angles": {"left": 130},  # s1
                    "drifts": {"left": 52},   # incorrect
                },
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())
        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.reps, 0)
        self.assertEqual(processor.improper_reps, 1)
        self.assertEqual(sound, "incorrect")

    def test_process_does_not_mark_improper_if_state_stays_s1(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 130},  # s1
                    "drifts": {"left": 60},   # incorrect
                }
            ],
        )
        self._set_identity_drawers(processor)
        processor.current_state = "s1"

        _, sound = processor.process(self.frame.copy())

        self.assertEqual(processor.improper_reps, 0)
        self.assertIsNone(sound)

    def test_process_clears_stale_display_text_after_threshold(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 100},  # s2
                    "drifts": {"left": 10},
                }
            ],
        )
        self._set_identity_drawers(processor)

        processor.display_text[2] = True
        processor.count_frames[2] = 51

        processor.process(self.frame.copy())

        self.assertFalse(processor.display_text[2])
        self.assertEqual(processor.count_frames[2], 0)

    def test_process_increments_feedback_frame_counter_for_active_message(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 100},  # s2
                    "drifts": {"left": 55},   # incorrect => display_text[0]
                }
            ],
        )
        self._set_identity_drawers(processor)

        processor.process(self.frame.copy())

        self.assertTrue(processor.display_text[0])
        self.assertEqual(processor.count_frames[0], 1)

    def test_process_updates_prev_and_current_state_between_calls(self):
        processor = ScriptedCurlProcessor(
            landmarks=build_fake_pose_landmarks(face_vis=1.0),
            thresholds=THRESHOLDS,
            script=[
                {
                    "active_arms": ["left"],
                    "angles": {"left": 100},  # s2
                    "drifts": {"left": 10},
                },
                {
                    "active_arms": ["left"],
                    "angles": {"left": 80},   # s3
                    "drifts": {"left": 10},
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
