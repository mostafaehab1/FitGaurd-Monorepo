import cv2
import numpy as np
from abc import ABC, abstractmethod
from utils import find_angle, draw_text, draw_dotted_line, get_landmark_features

class BaseExercise(ABC):
    def __init__(self, landmarks, thresholds, flip_frame=False):
        self.landmarks = landmarks
        self.thresholds = thresholds
        self.flip_frame = flip_frame
        
        self.state_seq = []           
        self.current_state = None
        self.prev_state = None
        self.incorrect_posture = False
        
        self.reps = 0               
        self.improper_reps = 0      
        self.play_sound = None
        
        self.display_text = np.full((5,), False) 
        self.count_frames = np.zeros((5,), dtype=np.int64)
        
        # Standard Colors (BGR)
        self.COLORS = {
            'blue'       : (255, 127, 0),
            'red'        : (50, 50, 255),
            'green'      : (127, 255, 0),
            'light_green': (127, 233, 100),
            'yellow'     : (0, 255, 255),
            'magenta'    : (255, 0, 255),
            'white'      : (255, 255, 255),
            'cyan'       : (255, 255, 0),
            'light_blue' : (255, 204, 102),
            'slate'      : (40, 40, 40),
            'light_gray' : (180, 180, 180)
        }
        
        self.font = cv2.FONT_HERSHEY_SIMPLEX
        self.linetype = cv2.LINE_AA

        self.dict_features = {
            'left': {'shoulder': 11, 'elbow': 13, 'wrist': 15, 'hip': 23, 'knee': 25, 'ankle': 27, 'foot': 31},
            'right': {'shoulder': 12, 'elbow': 14, 'wrist': 16, 'hip': 24, 'knee': 26, 'ankle': 28, 'foot': 32},
            'nose': 0
        }

    def _update_state_sequence(self, state):
        if state == 's2':
            if (('s3' not in self.state_seq) and (self.state_seq.count('s2') == 0)) or \
               (('s3' in self.state_seq) and (self.state_seq.count('s2') == 1)):
                self.state_seq.append(state)
        elif state == 's3':
            if (state not in self.state_seq) and 's2' in self.state_seq:
                self.state_seq.append(state)

    def get_vertical_angle(self, point_a, point_b, frame_width, frame_height):
        ref_point = np.array([point_a[0], point_a[1] + 100])
        return find_angle(point_b, ref_point, point_a)

    @abstractmethod
    def calculate_angles(self, w, h): pass
    @abstractmethod
    def get_state(self): pass
    @abstractmethod
    def check_form(self): pass 
    @abstractmethod
    def draw_annotations(self, frame): pass 

    # --- NEW SPLIT-SCREEN UI ---
    def draw_feedback(self, frame):
        h, w, _ = frame.shape
        
        # 1. Create the Sidebar (300px wide)
        sidebar_w = 300
        sidebar = np.zeros((h, sidebar_w, 3), dtype=np.uint8)
        sidebar[:] = self.COLORS['slate'] # Fill with dark slate color
        
        # 2. Combine Sidebar + Video
        # The video is NOT covered. It is shifted to the right.
        combined_frame = np.hstack((sidebar, frame))
        
        # 3. Draw UI Elements on the Sidebar (x=0 to x=300)
        
        # Header
        cv2.putText(combined_frame, "AI TRAINER", (20, 50), self.font, 1.0, self.COLORS['white'], 2, self.linetype)
        cv2.line(combined_frame, (20, 65), (280, 65), self.COLORS['light_gray'], 1)

        # Correct Reps
        cv2.putText(combined_frame, "REPS", (20, 110), self.font, 0.7, self.COLORS['light_gray'], 1, self.linetype)
        cv2.putText(combined_frame, str(self.reps), (20, 160), self.font, 2.0, self.COLORS['green'], 3, self.linetype)

        # Incorrect Reps
        cv2.putText(combined_frame, "ERRORS", (160, 110), self.font, 0.7, self.COLORS['light_gray'], 1, self.linetype)
        cv2.putText(combined_frame, str(self.improper_reps), (160, 160), self.font, 2.0, self.COLORS['red'], 3, self.linetype)

        cv2.line(combined_frame, (20, 190), (280, 190), self.COLORS['light_gray'], 1)

        # Feedback Messages
        cv2.putText(combined_frame, "FEEDBACK", (20, 230), self.font, 0.7, self.COLORS['light_gray'], 1, self.linetype)
        
        y_pos = 270
        has_feedback = False
        
        for idx, is_visible in enumerate(self.display_text):
            if is_visible:
                if hasattr(self, 'feedback_map') and idx in self.feedback_map:
                    msg, color = self.feedback_map[idx]
                    # Draw message in sidebar
                    draw_text(combined_frame, msg, pos=(30, y_pos), text_color=(255, 255, 255), text_color_bg=color)
                    y_pos += 50
                    has_feedback = True

        if not has_feedback:
             cv2.putText(combined_frame, "Good Form", (20, y_pos), self.font, 0.6, self.COLORS['green'], 1, self.linetype)

        # Debug State (Bottom)
        cv2.line(combined_frame, (20, h - 60), (280, h - 60), self.COLORS['light_gray'], 1)
        state_text = f"State: {self.current_state}"
        cv2.putText(combined_frame, state_text, (20, h - 25), self.font, 0.7, self.COLORS['yellow'], 1, self.linetype)

        return combined_frame

    def draw_skeleton(self, frame, side='left'):
        if side not in self.dict_features: return frame
        features = self.dict_features[side]
        pts = {}
        h, w, _ = frame.shape
        try:
            for name, idx in features.items():
                lm = self.landmarks.landmark[idx]
                pts[name] = (int(lm.x * w), int(lm.y * h))
            
            lines = [('shoulder','elbow'), ('elbow','wrist'), ('shoulder','hip'), 
                     ('hip','knee'), ('knee','ankle'), ('ankle','foot')]
            
            for start, end in lines:
                if start in pts and end in pts:
                    cv2.line(frame, pts[start], pts[end], self.COLORS['light_blue'], 4, self.linetype)
            for pt in pts.values():
                cv2.circle(frame, pt, 7, self.COLORS['yellow'], -1, self.linetype)
        except: pass
        return frame
    
    def draw_angle_visual(self, frame, center_pt, angle, draw_vertical=False, color=None):
        if color is None: color = self.COLORS['white']
        cv2.putText(frame, str(int(angle)), (center_pt[0] + 15, center_pt[1]), 
                   self.font, 0.8, self.COLORS['light_green'], 2, self.linetype)
        cv2.circle(frame, center_pt, 20, color, 3)
        if draw_vertical:
            draw_dotted_line(frame, center_pt, center_pt[1], center_pt[1] + 80, self.COLORS['blue'])
        return frame

    def process(self, frame):
        h, w, _ = frame.shape
        self.play_sound = None
        
        self.calculate_angles(w, h)
        
        current_state = self.get_state()
        self._update_state_sequence(current_state)

        if current_state == 's1':
            if len(self.state_seq) == 3 and not self.incorrect_posture:
                self.reps += 1
                self.play_sound = str(self.reps)
            elif 's2' in self.state_seq and len(self.state_seq) == 1:
                self.improper_reps += 1
                self.play_sound = 'incorrect'
            elif self.incorrect_posture:
                self.improper_reps += 1
                self.play_sound = 'incorrect'
            
            self.state_seq = []
            self.incorrect_posture = False
        
        else:
            self.check_form()
            mask = self.count_frames > 50 
            self.display_text[mask] = False
            self.count_frames[mask] = 0
            self.count_frames[self.display_text] += 1

        frame = self.draw_skeleton(frame)
        frame = self.draw_annotations(frame)
        frame = self.draw_feedback(frame) # <--- Now returns a wider frame
        
        return frame, self.play_sound