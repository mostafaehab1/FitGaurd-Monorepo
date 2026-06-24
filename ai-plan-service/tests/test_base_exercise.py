import sys
import unittest
from pathlib import Path

import cv2
import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from exercises.base_exercise import BaseExercise


class FakeLandmark:
    def __init__(self, x=0.5, y=0.5, visibility=1.0):
        self.x = x
        self.y = y
        self.visibility = visibility


class FakeLandmarkContainer:
    def __init__(self, landmarks):
        self.landmark = landmarks


def build_fake_pose_landmarks():
    points = [FakeLandmark() for _ in range(33)]

    # Left side chain
    points[11] = FakeLandmark(0.30, 0.25)
    points[13] = FakeLandmark(0.32, 0.40)
    points[15] = FakeLandmark(0.36, 0.55)
    points[23] = FakeLandmark(0.30, 0.50)
    points[25] = FakeLandmark(0.30, 0.68)
    points[27] = FakeLandmark(0.30, 0.86)
    points[31] = FakeLandmark(0.35, 0.92)

    # Right side chain
    points[12] = FakeLandmark(0.70, 0.25)
    points[14] = FakeLandmark(0.68, 0.40)
    points[16] = FakeLandmark(0.64, 0.55)
    points[24] = FakeLandmark(0.70, 0.50)
    points[26] = FakeLandmark(0.70, 0.68)
    points[28] = FakeLandmark(0.70, 0.86)
    points[32] = FakeLandmark(0.65, 0.92)

    return FakeLandmarkContainer(points)


class DummyExercise(BaseExercise):
    def __init__(self, landmarks=None, thresholds=None, states=None, check_form_callback=None):
        super().__init__(landmarks=landmarks, thresholds=thresholds or {}, flip_frame=False)
        self._states = list(states or ["s1"])
        self._state_index = 0
        self._check_form_callback = check_form_callback

        self.calculate_angles_calls = 0
        self.check_form_calls = 0
        self.draw_annotations_calls = 0

        self.feedback_map = {
            0: ("FORM ISSUE", self.COLORS["red"]),
            1: ("GOOD MOVE", self.COLORS["green"]),
        }

    def calculate_angles(self, w, h):
        self.calculate_angles_calls += 1
        self.last_frame_size = (w, h)

    def get_state(self):
        if self._state_index < len(self._states):
            state = self._states[self._state_index]
            self._state_index += 1
            return state
        return self._states[-1]

    def check_form(self):
        self.check_form_calls += 1
        if self._check_form_callback:
            self._check_form_callback(self)

    def draw_annotations(self, frame):
        self.draw_annotations_calls += 1
        cv2.line(frame, (0, 0), (8, 8), (255, 255, 255), 1)
        return frame


class TestBaseExercise(unittest.TestCase):
    def setUp(self):
        self.base_frame = np.zeros((120, 160, 3), dtype=np.uint8)

    def test_init_sets_expected_defaults(self):
        ex = DummyExercise()

        self.assertEqual(ex.state_seq, [])
        self.assertIsNone(ex.current_state)
        self.assertIsNone(ex.prev_state)
        self.assertFalse(ex.incorrect_posture)

        self.assertEqual(ex.reps, 0)
        self.assertEqual(ex.improper_reps, 0)
        self.assertIsNone(ex.play_sound)

        self.assertEqual(ex.display_text.shape, (5,))
        self.assertFalse(np.any(ex.display_text))
        self.assertEqual(ex.count_frames.shape, (5,))
        self.assertTrue(np.all(ex.count_frames == 0))

        self.assertIn("left", ex.dict_features)
        self.assertIn("right", ex.dict_features)
        self.assertEqual(ex.dict_features["nose"], 0)

    def test_update_state_sequence_valid_path(self):
        ex = DummyExercise()

        ex._update_state_sequence("s2")
        ex._update_state_sequence("s2")
        ex._update_state_sequence("s3")
        ex._update_state_sequence("s3")
        ex._update_state_sequence("s2")

        self.assertEqual(ex.state_seq, ["s2", "s3", "s2"])

    def test_update_state_sequence_ignores_invalid_order(self):
        ex = DummyExercise()

        ex._update_state_sequence("s3")
        self.assertEqual(ex.state_seq, [])

        ex._update_state_sequence("s1")
        self.assertEqual(ex.state_seq, [])

    def test_get_vertical_angle_with_simple_geometry(self):
        ex = DummyExercise()

        point_a = np.array([50, 50])
        point_b_up = np.array([50, 20])
        point_b_down = np.array([50, 80])

        angle_up = ex.get_vertical_angle(point_a, point_b_up, 100, 100)
        angle_down = ex.get_vertical_angle(point_a, point_b_down, 100, 100)

        self.assertGreaterEqual(angle_up, 170)
        self.assertLessEqual(angle_up, 180)
        self.assertGreaterEqual(angle_down, 0)
        self.assertLessEqual(angle_down, 10)

    def test_draw_feedback_adds_sidebar_and_content(self):
        ex = DummyExercise()

        out = ex.draw_feedback(self.base_frame.copy())

        self.assertEqual(out.shape, (120, 460, 3))
        self.assertGreater(np.count_nonzero(out), 0)

    def test_draw_feedback_changes_when_feedback_flags_are_on(self):
        ex = DummyExercise()
        tall_frame = np.zeros((520, 160, 3), dtype=np.uint8)

        plain = ex.draw_feedback(tall_frame.copy())

        ex.display_text[0] = True
        with_msg = ex.draw_feedback(tall_frame.copy())

        self.assertFalse(np.array_equal(plain, with_msg))

    def test_draw_skeleton_returns_unchanged_for_invalid_side(self):
        ex = DummyExercise(landmarks=build_fake_pose_landmarks())
        frame = self.base_frame.copy()

        out = ex.draw_skeleton(frame, side="unknown")

        self.assertTrue(np.array_equal(frame, out))

    def test_draw_skeleton_draws_for_valid_side(self):
        ex = DummyExercise(landmarks=build_fake_pose_landmarks())

        out = ex.draw_skeleton(self.base_frame.copy(), side="left")

        self.assertGreater(np.count_nonzero(out), 0)

    def test_draw_skeleton_handles_missing_landmarks_gracefully(self):
        ex = DummyExercise(landmarks=None)

        out = ex.draw_skeleton(self.base_frame.copy(), side="left")

        self.assertEqual(out.shape, self.base_frame.shape)

    def test_draw_angle_visual_draws_annotation_elements(self):
        ex = DummyExercise()

        out = ex.draw_angle_visual(self.base_frame.copy(), (40, 40), 45, draw_vertical=True)

        self.assertGreater(np.count_nonzero(out), 0)

    def test_process_counts_valid_rep_after_complete_state_cycle(self):
        ex = DummyExercise(
            landmarks=build_fake_pose_landmarks(),
            states=["s2", "s3", "s2", "s1"],
        )

        last_sound = None
        last_frame = None
        for _ in range(4):
            last_frame, last_sound = ex.process(self.base_frame.copy())

        self.assertEqual(ex.reps, 1)
        self.assertEqual(ex.improper_reps, 0)
        self.assertEqual(last_sound, "1")
        self.assertEqual(ex.state_seq, [])
        self.assertEqual(ex.check_form_calls, 3)
        self.assertEqual(last_frame.shape, (120, 460, 3))

    def test_process_counts_improper_rep_for_shallow_movement(self):
        ex = DummyExercise(states=["s2", "s1"])

        ex.process(self.base_frame.copy())
        _, sound = ex.process(self.base_frame.copy())

        self.assertEqual(ex.reps, 0)
        self.assertEqual(ex.improper_reps, 1)
        self.assertEqual(sound, "incorrect")
        self.assertEqual(ex.state_seq, [])

    def test_process_counts_improper_rep_when_posture_already_incorrect(self):
        ex = DummyExercise(states=["s1"])
        ex.incorrect_posture = True

        _, sound = ex.process(self.base_frame.copy())

        self.assertEqual(ex.improper_reps, 1)
        self.assertEqual(sound, "incorrect")
        self.assertFalse(ex.incorrect_posture)

    def test_process_does_not_call_check_form_on_start_state(self):
        ex = DummyExercise(states=["s1"])

        ex.process(self.base_frame.copy())

        self.assertEqual(ex.check_form_calls, 0)

    def test_process_clears_stale_feedback_after_threshold(self):
        ex = DummyExercise(states=["s2"])
        ex.display_text[2] = True
        ex.count_frames[2] = 51

        ex.process(self.base_frame.copy())

        self.assertFalse(ex.display_text[2])
        self.assertEqual(ex.count_frames[2], 0)

    def test_process_increments_feedback_frame_counter(self):
        def make_feedback_visible(instance):
            instance.display_text[1] = True

        ex = DummyExercise(states=["s2"], check_form_callback=make_feedback_visible)

        ex.process(self.base_frame.copy())

        self.assertTrue(ex.display_text[1])
        self.assertEqual(ex.count_frames[1], 1)


if __name__ == "__main__":
    unittest.main()
