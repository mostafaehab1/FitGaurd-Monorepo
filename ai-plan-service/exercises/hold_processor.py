import cv2
import numpy as np
import time
from .base_exercise import BaseExercise
from utils import find_angle, get_landmark_features, draw_text

class HoldProcessor(BaseExercise):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        super().__init__(landmarks, thresholds, flip_frame)
        
        self.feedback_map = {
            0: ("FIX HIPS / BACK", self.COLORS['red']),
            1: ("GOOD HOLD", self.COLORS['green']),
            2: ("GET INTO POSITION", self.COLORS['yellow']),
            3: ("LIFT KNEES", self.COLORS['red'])
        }
        
        self.active_limbs = []
        self.angles = {} 
        self.lines = {} 
        self.hip_flex = {} 
        
        self.total_good_time = 0
        self.total_bad_time = 0
        self.is_holding = False
        self.wrong_orientation = False 
        
        self.time_per_frame = 1.0 / 30.0 

    def get_active_limbs(self):
        VIS_THRESH = 0.65
        try:
            l_vis = self.landmarks.landmark[11].visibility 
            r_vis = self.landmarks.landmark[12].visibility 
            
            if l_vis > r_vis:
                return ['left'] if l_vis > VIS_THRESH else []
            else:
                return ['right'] if r_vis > VIS_THRESH else []
        except:
            return ['left']

    def calculate_angles(self, w, h):
        self.active_limbs = self.get_active_limbs()
        
        self.angles = {}     
        self.lines = {}     
        self.hip_flex = {}
        
        for side in self.active_limbs:
            shoulder, elbow, wrist, hip, knee, ankle, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)

            self.lines[side] = find_angle(shoulder, ankle, hip)
            self.angles[side] = find_angle(hip, ankle, knee)
            self.hip_flex[side] = find_angle(shoulder, knee, hip)

    def get_state(self): return "hold"
    def _get_limb_state(self, angle): return "hold"

    def check_form(self):
        self.incorrect_posture = False
        self.wrong_orientation = False
        
        target = self.thresholds.get('target_angle', 180)
        tolerance = self.thresholds.get('tolerance', 15)
        
        for side in self.active_limbs:
            idx = self.dict_features[side]
            shoulder_y = self.landmarks.landmark[idx['shoulder']].y
            ankle_y = self.landmarks.landmark[idx['ankle']].y
            knee_y = self.landmarks.landmark[idx['knee']].y
            hip_y = self.landmarks.landmark[idx['hip']].y

            if target == 180: 
                y_diff = abs(shoulder_y - ankle_y)
                if y_diff > 0.3: 
                    self.wrong_orientation = True
                    self.display_text[2] = True
                    return 

            elif target == 90:
                thigh_diff = abs(knee_y - hip_y)
                if thigh_diff > 0.2: 
                    self.wrong_orientation = True
                    self.display_text[2] = True
                    return

            metric = self.lines[side] 
            if target == 90: metric = self.angles[side]
            elif target == 150: 
                if side in self.hip_flex: metric = self.hip_flex[side]
            
            if not (target - tolerance <= metric <= target + tolerance):
                self.display_text[0] = True
                self.incorrect_posture = True

    # --- FIXED SPLIT-SCREEN UI ---
    def draw_feedback(self, frame):
        h, w, _ = frame.shape
        
        # Local UI Colors
        BG_DARK = (40, 40, 40)
        TEXT_WHITE = (245, 245, 245)
        TEXT_GRAY = (180, 180, 180)
        
        # 1. Create Sidebar (300px)
        sidebar_w = 300
        sidebar = np.zeros((h, sidebar_w, 3), dtype=np.uint8)
        sidebar[:] = BG_DARK
        
        # 2. Combine Sidebar + Video
        combined = np.hstack((sidebar, frame))
        
        # 3. Draw on Sidebar (x=0 to x=300)
        
        # Header
        cv2.putText(combined, "AI TRAINER", (20, 50), self.font, 1.0, TEXT_WHITE, 2, self.linetype)
        cv2.line(combined, (20, 65), (280, 65), TEXT_GRAY, 1)

        # Counters
        cv2.putText(combined, "TIME (SEC)", (20, 110), self.font, 0.7, TEXT_GRAY, 1, self.linetype)
        cv2.putText(combined, str(int(self.total_good_time)), (20, 160), self.font, 2.0, self.COLORS['green'], 3, self.linetype)
        
        cv2.putText(combined, "BAD TIME", (160, 110), self.font, 0.7, TEXT_GRAY, 1, self.linetype)
        cv2.putText(combined, str(int(self.total_bad_time)), (160, 160), self.font, 2.0, self.COLORS['red'], 3, self.linetype)

        cv2.line(combined, (20, 190), (280, 190), TEXT_GRAY, 1)

        # Feedback
        cv2.putText(combined, "FEEDBACK", (20, 230), self.font, 0.7, TEXT_GRAY, 1, self.linetype)
        y_pos = 270
        has_feedback = False
        
        for idx, is_visible in enumerate(self.display_text):
            if is_visible:
                if hasattr(self, 'feedback_map') and idx in self.feedback_map:
                    msg, color = self.feedback_map[idx]
                    draw_text(combined, msg, pos=(30, y_pos), text_color=(255,255,255), text_color_bg=color)
                    y_pos += 50
                    has_feedback = True
        
        if not has_feedback:
            if self.is_holding:
                cv2.putText(combined, "Holding...", (20, y_pos), self.font, 0.6, self.COLORS['green'], 1, self.linetype)
            else:
                cv2.putText(combined, "Get Ready...", (20, y_pos), self.font, 0.6, self.COLORS['yellow'], 1, self.linetype)

        # --- LIVE METRICS (Moved to Sidebar) ---
        # We iterate active_limbs here to print the angles cleanly on the side
        target = self.thresholds.get('target_angle', 180)
        tolerance = self.thresholds.get('tolerance', 15)
        limit_low = target - tolerance
        
        ty = h - 150
        cv2.putText(combined, "LIVE METRICS", (20, ty), self.font, 0.7, TEXT_GRAY, 1, self.linetype)
        ty += 30
        
        for side in self.active_limbs:
            # Determine metric
            metric = self.lines[side] 
            label = "BODY LINE"
            if target == 90: 
                metric = self.angles[side]
                label = "KNEES"
            elif target == 150:
                 if side in self.hip_flex: metric = self.hip_flex[side]
                 label = "HIPS"

            # Draw Angle Value
            l_color = self.COLORS['green'] if metric >= limit_low else self.COLORS['red']
            cv2.putText(combined, f"{label}: {int(metric)} deg", (20, ty), 
                       self.font, 0.8, l_color, 1, self.linetype)
        
        # Status
        status = "ACTIVE" if self.is_holding else "PAUSED"
        s_color = self.COLORS['green'] if self.is_holding else self.COLORS['yellow']
        cv2.putText(combined, f"STATUS: {status}", (20, h - 25), self.font, 0.8, s_color, 1, self.linetype)

        return combined

    def draw_annotations(self, frame):
        h, w, _ = frame.shape
        target = self.thresholds.get('target_angle', 180)
        
        # Draw ONLY visuals on the body. No text.
        for side in self.active_limbs:
            shoulder, _, _, hip, knee, _, _ = \
                get_landmark_features(self.landmarks.landmark, self.dict_features, side, w, h)
            
            # Determine what to draw
            if target == 90: 
                draw_pt = knee
                metric = self.angles[side]
            else: 
                draw_pt = hip
                metric = self.lines[side]

            color = self.COLORS['white']
            if self.incorrect_posture: color = self.COLORS['red']
            if self.wrong_orientation: color = self.COLORS['yellow']
            
            self.draw_angle_visual(frame, draw_pt, metric, draw_vertical=False, color=color)

        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None
        
        self.calculate_angles(w, h)
        
        # Validation: If no user, draw error on COMBINED frame
        if not self.active_limbs:
            combined = self.draw_feedback(frame)
            # Offset x by 300 for video area
            cv2.putText(combined, "GET INTO POSITION", (300 + int(w/2)-110, int(h/2)), self.font, 1.0, self.COLORS['red'], 2, self.linetype)
            return combined, self.play_sound

        self.check_form()
        
        if self.wrong_orientation:
            self.is_holding = False
        elif self.incorrect_posture:
            self.is_holding = False
            self.total_bad_time += self.time_per_frame
            self.improper_reps = int(self.total_bad_time)
        else:
            self.is_holding = True
            self.total_good_time += self.time_per_frame
            self.reps = int(self.total_good_time)

        mask = self.count_frames > 50
        self.display_text[mask] = False
        self.count_frames[mask] = 0
        self.count_frames[self.display_text] += 1

        for side in self.active_limbs:
            frame = self.draw_skeleton(frame, side)
            
        frame = self.draw_annotations(frame)
        frame = self.draw_feedback(frame) # Returns wider frame
        
        return frame, self.play_sound