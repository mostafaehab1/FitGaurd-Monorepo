import cv2
import numpy as np
from .base_exercise import BaseExercise
from utils import find_angle, get_landmark_features

class HingeProcessor(BaseExercise):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        super().__init__(landmarks, thresholds, flip_frame)
        
        # RESTORED STANDARD KEYS ('red', 'blue', 'yellow')
        self.feedback_map = {
            0: ("KEEP CHEST UP", self.COLORS['red']),
            1: ("GOOD HINGE", self.COLORS['blue']),
            4: ("GO DEEPER", self.COLORS['yellow']) 
        }
        
        self.active_limbs = []
        self.angles = {} 
        self.leans = {} 
        
        self.has_peaked = {'left': False, 'right': False}
        self.sub_reps = {'left': 0, 'right': 0}
        
        self.limb_states = {'left': 's1', 'right': 's1'}
        self.is_bilateral = False 
        self.has_seen_start_position = False
        self.min_angles = {'left': 180.0, 'right': 180.0}
        self.intent_buffer = 15

    def get_active_limbs(self):
        VIS_THRESH = 0.65
        try:
            l_vis = self.landmarks.landmark[23].visibility 
            r_vis = self.landmarks.landmark[24].visibility 
            
            # Winner Takes All (Side View)
            if l_vis > r_vis:
                return ['left'] if l_vis > VIS_THRESH else []
            else:
                return ['right'] if r_vis > VIS_THRESH else []
        except:
            return []

    def calculate_angles(self, w, h):
        self.active_limbs = self.get_active_limbs()
        self.is_bilateral = False 
        if not self.active_limbs:
            self.angles = {}
            self.leans = {}
            return
        self.leans = {}     
        
        for side in self.active_limbs:
            shoulder_2d, _, _, hip_2d, knee_2d, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)

            raw_angle = find_angle(shoulder_2d, knee_2d, hip_2d)
            if side in self.angles:
                self.angles[side] = (0.4 * raw_angle) + (0.6 * self.angles[side])
            else:
                self.angles[side] = raw_angle

            self.leans[side] = self.get_vertical_angle(hip_2d, shoulder_2d, w, h)

    def _get_limb_state(self, angle):
        start_thresh = self.thresholds['start_angle'] 
        depth_thresh = self.thresholds['depth_angle'] 
        
        if angle >= start_thresh: return 's1'
        elif angle <= depth_thresh: return 's3'
        else: return 's2'

    def get_state(self):
        return self.current_state

    def check_form(self):
        if not self.active_limbs: return
        if self.current_state == 's1': return 

        for side in self.active_limbs:
            lean = self.leans[side]
            deviation = 180 - lean
            
            if deviation > self.thresholds['max_torso_lean']:
                self.display_text[0] = True
                self.incorrect_posture = True

    def draw_annotations(self, frame):
        h, w, _ = frame.shape
        
        start_lim = self.thresholds['start_angle']
        depth_lim = self.thresholds['depth_angle']
        lean_lim = self.thresholds['max_torso_lean']

        for side in self.active_limbs:
            shoulder, _, _, hip, _, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)

            curr_angle = self.angles[side]
            curr_lean = self.leans[side]

            # 1. Visuals on Body
            self.draw_angle_visual(frame, hip, curr_angle, draw_vertical=False)
            
            color = self.COLORS['white']
            dev = 180 - curr_lean
            if self.display_text[0] and dev > lean_lim:
                color = self.COLORS['red'] # Restored 'red'
            self.draw_angle_visual(frame, shoulder, curr_lean, draw_vertical=True, color=color)

            # 2. Text in Sidebar (Clean UI)
            tx = 20 # Keep text on left (sidebar)
            ty = h - 250 
            gap = 40
            
            cv2.putText(frame, "LIVE METRICS", (tx, ty), self.font, 0.7, self.COLORS['white'], 1, self.linetype)
            ty += 30

            # A. Lockout Status
            # Restored 'green' and 'yellow'
            s_color = self.COLORS['green'] if curr_angle >= start_lim else self.COLORS['yellow']
            cv2.putText(frame, f"LOCKOUT: {int(curr_angle)} / {start_lim}", (tx, ty), 
                       self.font, 0.6, s_color, 1, self.linetype)
            
            # B. Depth Status
            d_color = self.COLORS['green'] if curr_angle <= depth_lim else self.COLORS['yellow']
            cv2.putText(frame, f"HINGE: {int(curr_angle)} / {depth_lim}", (tx, ty + gap), 
                       self.font, 0.6, d_color, 1, self.linetype)
            
            # C. Lean Status
            # Restored 'red'
            l_color = self.COLORS['green'] if dev <= lean_lim else self.COLORS['red']
            cv2.putText(frame, f"LEAN: {int(dev)} (Max {lean_lim})", (tx, ty + gap*2), 
                       self.font, 0.6, l_color, 1, self.linetype)
            
            # D. State Debug
            # Restored 'cyan'
            state_color = self.COLORS['cyan']
            state_msg = f"STATE: {self._get_limb_state(curr_angle)}"
            cv2.putText(frame, state_msg, (tx, ty + gap*3), 
                       self.font, 0.8, state_color, 1, self.linetype)

        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None
        
        self.calculate_angles(w, h)
        if not self.active_limbs:
            frame = self.draw_feedback(frame)
            cv2.putText(frame, "GET INTO HINGE POSITION", (int(w/2)-145, int(h/2)), self.font, 1.0, self.COLORS['red'], 2, self.linetype)
            return frame, self.play_sound
        
        FACE_THRESH = 0.6
        if self.landmarks.landmark[0].visibility < FACE_THRESH:
            cv2.putText(frame, "SHOW FACE", (int(w/2)-80, int(h/2)), self.font, 1.0, self.COLORS['yellow'], 2, self.linetype)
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
            if len(self.active_limbs) == 1:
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