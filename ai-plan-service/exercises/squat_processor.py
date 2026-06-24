import cv2
import numpy as np
from .base_exercise import BaseExercise
from utils import find_angle, get_landmark_features


class SquatProcessor(BaseExercise):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        super().__init__(landmarks, thresholds, flip_frame)

        self.feedback_map = {
            0: ("DONT LEAN FORWARD", self.COLORS['red']),
            1: ("GOOD DEPTH", self.COLORS['blue']),
            2: ("KNEES CAVING IN", self.COLORS['red']),
            4: ("GO LOWER", self.COLORS['yellow'])
        }

        self.active_limbs = []
        self.angles = {}
        self.leans = {}

        self.has_peaked = {'left': False, 'right': False}
        self.sub_reps = {'left': 0, 'right': 0}

        self.limb_states = {'left': 's1', 'right': 's1'}
        self.is_bilateral = False
        self.has_seen_start_position = False

        self.knee_dist_x = 0
        self.ankle_dist_x = 0

        self.min_angles = {'left': 180.0, 'right': 180.0}
        self.intent_buffer = 15

    def get_active_limbs(self):
        vis_thresh = 0.65
        if not self.landmarks or not hasattr(self.landmarks, 'landmark'):
            return []

        try:
            lm = self.landmarks.landmark
            left_vis = float(np.mean([lm[23].visibility, lm[25].visibility, lm[27].visibility]))
            right_vis = float(np.mean([lm[24].visibility, lm[26].visibility, lm[28].visibility]))

            left_visible = left_vis > vis_thresh
            right_visible = right_vis > vis_thresh

            if left_visible and right_visible:
                return []
            if left_visible:
                return ['left']
            if right_visible:
                return ['right']
            return []
        except Exception:
            return []

    def calculate_angles(self, w, h):
        self.active_limbs = self.get_active_limbs()
        self.is_bilateral = len(self.active_limbs) == 2

        self.leans = {}

        for side in self.active_limbs:
            lm = self.landmarks.landmark
            shoulder_2d, _, _, hip_2d, knee_2d, ankle_2d, _ = get_landmark_features(
                lm, self.dict_features, side, w, h
            )

            raw_angle = find_angle(hip_2d, ankle_2d, knee_2d)
            if side in self.angles:
                self.angles[side] = (0.4 * raw_angle) + (0.6 * self.angles[side])
            else:
                self.angles[side] = raw_angle

            self.leans[side] = self.get_vertical_angle(hip_2d, shoulder_2d, w, h)

        if self.is_bilateral:
            l_knee_x = self.landmarks.landmark[25].x * w
            r_knee_x = self.landmarks.landmark[26].x * w
            l_ankle_x = self.landmarks.landmark[27].x * w
            r_ankle_x = self.landmarks.landmark[28].x * w

            self.knee_dist_x = abs(l_knee_x - r_knee_x)
            self.ankle_dist_x = abs(l_ankle_x - r_ankle_x)

    def _get_limb_state(self, angle):
        start_thresh = self.thresholds['start_angle']
        depth_thresh = self.thresholds['depth_angle']

        if angle >= start_thresh:
            return 's1'
        if angle <= depth_thresh:
            return 's3'
        return 's2'

    def get_state(self):
        return self.current_state

    def check_form(self):
        if self.is_bilateral:
            if self.ankle_dist_x > 0:
                ratio = self.knee_dist_x / self.ankle_dist_x
                if ratio < 0.75:
                    self.display_text[2] = True
                    self.incorrect_posture = True
        else:
            for side in self.active_limbs:
                lean = self.leans[side]
                if (180 - lean) > self.thresholds['error_back_lean']:
                    self.display_text[0] = True
                    self.incorrect_posture = True

    def draw_annotations(self, frame):
        h, w, _ = frame.shape
        lean_lim = self.thresholds['error_back_lean']

        for side in self.active_limbs:
            shoulder, _, _, hip, knee, _, _ = get_landmark_features(
                self.landmarks.landmark, self.dict_features, side, w, h
            )

            curr_angle = self.angles[side]
            curr_lean = self.leans[side]

            self.draw_angle_visual(frame, knee, curr_angle, draw_vertical=False)

            if not self.is_bilateral:
                color = self.COLORS['white']
                if self.display_text[0] and (180 - curr_lean) > lean_lim:
                    color = self.COLORS['red']
                self.draw_angle_visual(frame, hip, curr_lean, draw_vertical=True, color=color)

        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None

        self.calculate_angles(w, h)

        if not self.active_limbs:
            frame = self.draw_feedback(frame)
            cv2.putText(
                frame,
                "GET INTO SQUAT POSITION",
                (300 + int(w / 2) - 150, int(h / 2)),
                self.font,
                1.0,
                self.COLORS['red'],
                2,
                self.linetype,
            )
            return frame, self.play_sound

        if self.is_bilateral:
            frame = self.draw_feedback(frame)
            cv2.putText(
                frame,
                "TURN SIDEWAYS FOR 2D SQUAT TRACKING",
                (int(w * 0.06), int(h / 2)),
                self.font,
                0.8,
                self.COLORS['yellow'],
                2,
                self.linetype,
            )
            for side in ['left', 'right']:
                self.min_angles[side] = 180.0
            return frame, self.play_sound

        self.check_form()

        start_thresh = self.thresholds['start_angle']
        registered_good_rep = False
        registered_error_rep = False
        had_start_position_before_frame = self.has_seen_start_position

        for side in self.active_limbs:
            angle = self.angles[side]
            current_limb_state = self._get_limb_state(angle)
            previous_limb_state = self.limb_states.get(side, 's1')

            self.limb_states[side] = current_limb_state

            if current_limb_state in ['s2', 's3']:
                if self.has_seen_start_position:
                    self.min_angles[side] = min(self.min_angles[side], angle)
                    if current_limb_state == 's3':
                        self.has_peaked[side] = True
                        self.display_text[1] = True

            elif current_limb_state == 's1':
                if not self.has_seen_start_position:
                    self.has_seen_start_position = True

                if self.has_peaked[side]:
                    if not self.incorrect_posture:
                        self.sub_reps[side] += 1
                        registered_good_rep = True
                    else:
                        registered_error_rep = True
                    self.has_peaked[side] = False

                elif previous_limb_state == 's2':
                    if self.min_angles[side] < (start_thresh - self.intent_buffer):
                        self.display_text[4] = True
                        registered_error_rep = True

                self.min_angles[side] = 180.0

        previous_reps = self.reps
        if registered_good_rep:
            if self.is_bilateral:
                self.reps = min(self.sub_reps['left'], self.sub_reps['right'])
            elif len(self.active_limbs) == 1:
                self.reps = self.sub_reps[self.active_limbs[0]]

            if self.reps > previous_reps:
                self.play_sound = str(self.reps)

        if registered_error_rep:
            self.improper_reps += 1
            self.play_sound = 'incorrect'

        if all(self.limb_states.get(side) == 's1' for side in self.active_limbs):
            self.incorrect_posture = False

        self.prev_state = self.current_state
        if self.active_limbs:
            self.current_state = self._get_limb_state(self.angles[self.active_limbs[0]])

        mask = self.count_frames > 50
        self.display_text[mask] = False
        self.count_frames[mask] = 0
        self.count_frames[self.display_text] += 1

        for side in self.active_limbs:
            frame = self.draw_skeleton(frame, side)

        frame = self.draw_annotations(frame)
        frame = self.draw_feedback(frame)

        return frame, self.play_sound
