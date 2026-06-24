import cv2
import numpy as np
from .base_exercise import BaseExercise
from utils import find_angle, get_landmark_features

class PressProcessor(BaseExercise):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        super().__init__(landmarks, thresholds, flip_frame)
        self.feedback_map = {
            0: ("FIX HIPS / BACK", self.COLORS['red']),
            1: ("LOCK OUT ARMS", self.COLORS['blue']),
            4: ("GO LOWER", self.COLORS['yellow'])
        }
        self.active_limbs = []
        self.angles = {} 
        self.lines = {} 
        self.has_peaked = {'left': False, 'right': False}
        self.sub_reps = {'left': 0, 'right': 0}
        self.is_bilateral = False
        self.limb_states = {'left': 's1', 'right': 's1'}
        self.has_seen_start_position = False
        self.min_angles = {'left': 180.0, 'right': 180.0}
        self.body_angles = {}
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
            self.lines = {}
            self.body_angles = {}
            return
        self.lines = {}     
        self.body_angles = {}
        
        for side in self.active_limbs:
            shoulder_2d, elbow_2d, wrist_2d, hip_2d, knee_2d, ankle_2d, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            raw_angle = find_angle(shoulder_2d, wrist_2d, elbow_2d)
            if side in self.angles:
                self.angles[side] = (0.4 * raw_angle) + (0.6 * self.angles[side])
            else:
                self.angles[side] = raw_angle
            self.lines[side] = find_angle(shoulder_2d, ankle_2d, hip_2d)
            self.body_angles[side] = self.get_vertical_angle(hip_2d, shoulder_2d, w, h)

    def _get_limb_state(self, angle):
        start_thresh = self.thresholds['start_angle']   
        bottom_thresh = self.thresholds['bottom_angle'] 
        if angle >= start_thresh: return 's1'
        elif angle <= bottom_thresh: return 's3'
        else: return 's2'

    def get_state(self): return self.current_state

    def check_form(self):
        if not self.active_limbs: return
        for side in self.active_limbs:
            line = self.lines[side]
            if line < self.thresholds['error_hip_sag']:
                self.display_text[0] = True
                self.incorrect_posture = True

    def draw_annotations(self, frame):
        h, w, _ = frame.shape
        hip_lim = self.thresholds['error_hip_sag']

        for side in self.active_limbs:
            shoulder, elbow, _, hip, _, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            curr_angle = self.angles[side]
            curr_line = self.lines[side]

            self.draw_angle_visual(frame, elbow, curr_angle, draw_vertical=False)
            
            color = self.COLORS['white']
            if self.display_text[0] and curr_line < hip_lim:
                color = self.COLORS['red']
            self.draw_angle_visual(frame, hip, curr_line, draw_vertical=False, color=color)
        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None
        
        self.calculate_angles(w, h)
        if not self.active_limbs:
            frame = self.draw_feedback(frame)
            cv2.putText(frame, "GET INTO PUSH-UP POSITION", (int(w/2)-170, int(h/2)), self.font, 1.0, self.COLORS['red'], 2, self.linetype)
            return frame, self.play_sound

        # Check Face + Ankle (Full body needed for pushup form)
        FACE_THRESH = 0.6
        ANKLE_THRESH = 0.6
        face_vis = self.landmarks.landmark[0].visibility > FACE_THRESH
        feet_vis = True
        for side in self.active_limbs:
            ankle_idx = self.dict_features[side]['ankle']
            if self.landmarks.landmark[ankle_idx].visibility < ANKLE_THRESH: feet_vis = False
            
        if not face_vis or not feet_vis:
            warning = "SHOW FULL BODY"
            cv2.putText(frame, warning, (int(w/2)-100, int(h/2)), self.font, 1.0, self.COLORS['yellow'], 2, self.linetype)
            for side in self.active_limbs: frame = self.draw_skeleton(frame, side)
            frame = self.draw_feedback(frame)
            return frame, self.play_sound

        if self.body_angles and min(self.body_angles.values()) > 140:
            cv2.putText(frame, "GET INTO PUSH-UP POSITION", (int(w/2)-170, int(h/2)), self.font, 1.0, self.COLORS['red'], 2, self.linetype)
            for side in self.active_limbs: frame = self.draw_skeleton(frame, side)
            frame = self.draw_feedback(frame)
            return frame, self.play_sound

        self.check_form()
        start_thresh = self.thresholds['start_angle']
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