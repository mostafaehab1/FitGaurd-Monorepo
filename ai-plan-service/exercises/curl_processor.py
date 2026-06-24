import cv2
import numpy as np
from .base_exercise import BaseExercise
from utils import find_angle, find_angle_3d, get_landmark_features

class CurlProcessor(BaseExercise):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        super().__init__(landmarks, thresholds, flip_frame)
        self.feedback_map = {
            0: ("KEEP ELBOWS PINNED", self.COLORS['red']),
            1: ("FULL RANGE OF MOTION", self.COLORS['blue']),
            2: ("SYNC YOUR ARMS", self.COLORS['yellow'])
        }
        self.active_arms = []
        self.angles = {}
        self.drifts = {}
        self.has_peaked = {'left': False, 'right': False}
        self.sub_reps = {'left': 0, 'right': 0}
        self.is_bilateral = False 
        self.limb_states = {'left': 's1', 'right': 's1'}
        self.has_seen_start_position = False
        self.min_angles = {'left': 180.0, 'right': 180.0}
        self.intent_buffer = 15

    def get_active_arms(self):
        VIS_THRESH = 0.65 
        try:
            l_vis = self.landmarks.landmark[11].visibility 
            r_vis = self.landmarks.landmark[12].visibility 
            active = []
            if l_vis > VIS_THRESH: active.append('left')
            if r_vis > VIS_THRESH: active.append('right')
            if not active: return [] 
            return active
        except: return [] 

    def calculate_angles(self, w, h):
        self.active_arms = self.get_active_arms()
        self.is_bilateral = len(self.active_arms) == 2
        if not self.active_arms:
            self.angles = {}
            self.drifts = {}
            return
        self.drifts = {}     
        
        for side in self.active_arms:
            shoulder, elbow, wrist, _, _, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            if len(self.active_arms) == 1:
                raw_angle = find_angle(shoulder, wrist, elbow)
            else:
                shoulder_idx = self.dict_features[side]['shoulder']
                elbow_idx = self.dict_features[side]['elbow']
                wrist_idx = self.dict_features[side]['wrist']

                shoulder_3d = np.array([
                    self.landmarks.landmark[shoulder_idx].x * w,
                    self.landmarks.landmark[shoulder_idx].y * h,
                    getattr(self.landmarks.landmark[shoulder_idx], 'z', 0) * w * 0.4,
                ])
                elbow_3d = np.array([
                    self.landmarks.landmark[elbow_idx].x * w,
                    self.landmarks.landmark[elbow_idx].y * h,
                    getattr(self.landmarks.landmark[elbow_idx], 'z', 0) * w * 0.4,
                ])
                wrist_3d = np.array([
                    self.landmarks.landmark[wrist_idx].x * w,
                    self.landmarks.landmark[wrist_idx].y * h,
                    getattr(self.landmarks.landmark[wrist_idx], 'z', 0) * w * 0.4,
                ])

                raw_angle = find_angle_3d(shoulder_3d, elbow_3d, wrist_3d)
            if side in self.angles:
                self.angles[side] = (0.4 * raw_angle) + (0.6 * self.angles[side])
            else:
                self.angles[side] = raw_angle 
            self.drifts[side] = self.get_vertical_angle(shoulder, elbow, w, h)

    def draw_skeleton(self, frame, side='left'):
        if side not in self.dict_features:
            return frame

        features = self.dict_features[side]
        pts = {}
        h, w, _ = frame.shape

        try:
            for name, idx in features.items():
                lm = self.landmarks.landmark[idx]
                pts[name] = (int(lm.x * w), int(lm.y * h))

            for start, end in [('shoulder', 'elbow'), ('elbow', 'wrist')]:
                if start in pts and end in pts:
                    cv2.line(frame, pts[start], pts[end], self.COLORS['cyan'], 2, self.linetype)

            for pt in pts.values():
                cv2.circle(frame, pt, 5, self.COLORS['yellow'], -1, self.linetype)
        except Exception:
            pass

        return frame

    def _get_limb_state(self, angle):
        down_thresh = self.thresholds['down_angle']
        up_thresh = self.thresholds['up_angle']
        if angle >= down_thresh: return 's1'
        elif angle <= up_thresh: return 's3'
        else: return 's2'

    def get_state(self): return self.current_state

    def check_form(self):
        if not self.active_arms: return
        for side in self.active_arms:
            drift = self.drifts[side]
            if drift > self.thresholds['error_elbow_drift']:
                self.display_text[0] = True
                self.incorrect_posture = True

    def draw_annotations(self, frame):
        h, w, _ = frame.shape
        for side in self.active_arms:
            shoulder, elbow, wrist, _, _, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            
            curr_angle = self.angles[side]
            curr_drift = self.drifts[side]

            self.draw_angle_visual(frame, elbow, curr_angle, draw_vertical=False)
            
            color = self.COLORS['white']
            if self.display_text[0] and curr_drift > self.thresholds['error_elbow_drift']:
                color = self.COLORS['red']
            self.draw_angle_visual(frame, shoulder, curr_drift, draw_vertical=True, color=color)
        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None
        
        self.calculate_angles(w, h)
        if not self.active_arms:
            frame = self.draw_feedback(frame)
            cv2.putText(frame, "GET INTO CURL POSITION", (int(w/2)-140, int(h/2)), self.font, 1.0, self.COLORS['red'], 2, self.linetype)
            return frame, self.play_sound
        
        FACE_THRESH = 0.6
        if self.landmarks.landmark[0].visibility < FACE_THRESH:
            cv2.putText(frame, "SHOW FACE", (int(w/2)-80, int(h/2)), self.font, 1.0, self.COLORS['yellow'], 2, self.linetype)
            frame = self.draw_feedback(frame)
            return frame, self.play_sound

        self.check_form()
        
        start_thresh = self.thresholds['down_angle']
        registered_good_rep = False
        registered_error_rep = False
        had_start_position_before_frame = self.has_seen_start_position
        
        for side in self.active_arms:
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
                        self.display_text[1] = True
                        registered_error_rep = True

                self.min_angles[side] = 180.0

        previous_reps = self.reps
        if registered_good_rep:
            if self.is_bilateral:
                self.reps = min(self.sub_reps['left'], self.sub_reps['right'])
            elif len(self.active_arms) == 1:
                self.reps = self.sub_reps[self.active_arms[0]]

            if self.reps > previous_reps:
                self.play_sound = str(self.reps)

        if registered_error_rep:
            self.improper_reps += 1
            self.play_sound = 'incorrect'

        if all(self.limb_states.get(side) == 's1' for side in self.active_arms):
            self.incorrect_posture = False

        if self.active_arms:
            self.prev_state = self.current_state
            self.current_state = self._get_limb_state(self.angles[self.active_arms[0]])
            
        mask = self.count_frames > 50
        self.display_text[mask] = False
        self.count_frames[mask] = 0
        self.count_frames[self.display_text] += 1
            
        for side in self.active_arms:
            frame = self.draw_skeleton(frame, side)
        frame = self.draw_annotations(frame)
        frame = self.draw_feedback(frame)
        return frame, self.play_sound