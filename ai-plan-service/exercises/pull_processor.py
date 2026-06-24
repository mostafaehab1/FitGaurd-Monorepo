import cv2
import numpy as np
from .base_exercise import BaseExercise
from utils import find_angle, get_landmark_features

class PullProcessor(BaseExercise):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        super().__init__(landmarks, thresholds, flip_frame)
        self.feedback_map = {
            0: ("DONT LEAN BACK", self.COLORS['red']),
            1: ("FULL EXTENSION", self.COLORS['blue']),
            4: ("FULL RANGE OF MOTION", self.COLORS['yellow'])
        }
        self.active_limbs = []
        self.angles = {} 
        self.leans = {} 
        self.has_peaked = {'left': False, 'right': False}
        self.sub_reps = {'left': 0, 'right': 0}
        self.is_bilateral = False
        self.limb_states = {'left': 's1', 'right': 's1'}
        self.has_seen_start_position = False
        self.min_angles = {'left': 180.0, 'right': 180.0}
        self.intent_buffer = 15

    def get_active_limbs(self):
        VIS_THRESH = 0.65
        try:
            l_vis = self.landmarks.landmark[13].visibility 
            r_vis = self.landmarks.landmark[14].visibility 
            active = []
            if l_vis > VIS_THRESH: active.append('left')
            if r_vis > VIS_THRESH: active.append('right')
            if len(active) == 2:
                if abs(l_vis - r_vis) > 0.2:
                    return ['left'] if l_vis > r_vis else ['right']
            if not active: return []
            return active
        except: return []

    def calculate_angles(self, w, h):
        self.active_limbs = self.get_active_limbs()
        self.is_bilateral = len(self.active_limbs) == 2
        if not self.active_limbs:
            self.angles = {}
            self.leans = {}
            return
        self.leans = {}     
        
        for side in self.active_limbs:
            shoulder_2d, elbow_2d, wrist_2d, hip_2d, _, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            raw_angle = find_angle(shoulder_2d, wrist_2d, elbow_2d)
            if side in self.angles:
                self.angles[side] = (0.4 * raw_angle) + (0.6 * self.angles[side])
            else:
                self.angles[side] = raw_angle
            self.leans[side] = self.get_vertical_angle(hip_2d, shoulder_2d, w, h)

    def _get_limb_state(self, angle):
        start_thresh = self.thresholds['extended_angle'] 
        peak_thresh = self.thresholds['contracted_angle'] 
        if angle >= start_thresh: return 's1'
        elif angle <= peak_thresh: return 's3'
        else: return 's2'

    def get_state(self): return self.current_state

    def check_form(self):
        if not self.active_limbs: return
        for side in self.active_limbs:
            lean = self.leans[side]
            dev = 180 - lean
            if dev > self.thresholds['max_lean']:
                self.display_text[0] = True
                self.incorrect_posture = True

    def draw_annotations(self, frame):
        h, w, _ = frame.shape
        lean_lim = self.thresholds['max_lean']

        for side in self.active_limbs:
            shoulder, elbow, _, hip, _, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            curr_angle = self.angles[side]
            curr_lean = self.leans[side]

            self.draw_angle_visual(frame, elbow, curr_angle, draw_vertical=False)
            
            color = self.COLORS['white']
            dev = 180 - curr_lean
            if self.display_text[0] and dev > lean_lim:
                color = self.COLORS['red']
            self.draw_angle_visual(frame, hip, curr_lean, draw_vertical=True, color=color)
        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None
        
        self.calculate_angles(w, h)
        if not self.active_limbs:
            frame = self.draw_feedback(frame)
            cv2.putText(frame, "GET INTO PULL POSITION", (int(w/2)-145, int(h/2)), self.font, 1.0, self.COLORS['red'], 2, self.linetype)
            return frame, self.play_sound

        self.check_form()
        start_thresh = self.thresholds['extended_angle']
        registered_good_rep = False
        registered_error_rep = False
        had_start_position_before_frame = self.has_seen_start_position
        
        for side in self.active_limbs:
            angle = self.angles[side]
            state = self._get_limb_state(angle)
            previous_limb_state = self.limb_states.get(side, 's1')
            self.limb_states[side] = state

            if state in ['s2', 's3']:
                self.min_angles[side] = min(self.min_angles[side], angle)
                if state == 's3':
                    self.has_peaked[side] = True

            elif state == 's1':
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
                side = self.active_limbs[0]
                self.reps = self.sub_reps[side]

            if self.reps > previous_reps:
                self.play_sound = str(self.reps)

        if registered_error_rep:
            self.improper_reps += 1
            self.play_sound = 'incorrect'

        if all(self.limb_states.get(side) == 's1' for side in self.active_limbs):
            self.incorrect_posture = False

        if self.active_limbs:
            self.prev_state = self.current_state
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