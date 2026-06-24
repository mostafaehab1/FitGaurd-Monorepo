import cv2
import mediapipe as mp
import time

# Import processors
from exercises.squat_processor import SquatProcessor
from exercises.curl_processor import CurlProcessor
from exercises.press_processor import PressProcessor
from exercises.hold_processor import HoldProcessor
from exercises.hinge_processor import HingeProcessor # <--- Already imported here
# from exercises.pull_processor import PullProcessor # Uncomment if you have this file created
from exercises.lunge_processor import LungeProcessor # Added Lunge just in case

from configs.exercise_config import EXERCISE_CONFIG

# --- CONFIGURATION ---
# Use 0 for Webcam, or 'filename.mp4' for video
VIDEO_PATH = 'test2.mp4'
# Set the exercise to 'deadlift' or whatever key you used in config for hinge
EXERCISE_NAME = 'bicep_curl'
# ---------------------

# 1. Setup MediaPipe
mp_pose = mp.solutions.pose
pose = mp_pose.Pose(
    static_image_mode=False,
    min_detection_confidence=0.5, 
    min_tracking_confidence=0.5
)

# 2. Initialize Logic
if EXERCISE_NAME not in EXERCISE_CONFIG:
    print(f"Error: '{EXERCISE_NAME}' not found config.")
    exit()

config = EXERCISE_CONFIG[EXERCISE_NAME]
print(f"\nLOADING: {EXERCISE_NAME} ({config['type']})")

processor = None
if config['type'] == 'squat': 
    processor = SquatProcessor(None, config['thresholds'])
elif config['type'] == 'curl': 
    processor = CurlProcessor(None, config['thresholds'])
elif config['type'] == 'press': 
    processor = PressProcessor(None, config['thresholds'])
elif config['type'] == 'hold': 
    processor = HoldProcessor(None, config['thresholds'])
elif config['type'] == 'hinge': 
    # --- ADDED HINGE LOGIC HERE ---
    processor = HingeProcessor(None, config['thresholds'])
elif config['type'] == 'lunge':
    processor = LungeProcessor(None, config['thresholds'])
elif config['type'] == 'pull':
    # processor = PullProcessor(None, config['thresholds'])
    pass

if processor is None:
    print(f"Error: No processor class found for type '{config['type']}'")
    exit()

# 3. Load Camera
cap = cv2.VideoCapture(VIDEO_PATH)
if not cap.isOpened():
    print(f"Error: Could not open Camera {VIDEO_PATH}")
    exit()

# 4. Setup Window
window_name = 'AI Trainer Live'
cv2.namedWindow(window_name, cv2.WINDOW_NORMAL)
cv2.resizeWindow(window_name, 1280, 720) 

print("Starting Live Feed... Press 'f' for Fullscreen, 'q' to Quit.")

prev_time = 0
is_fullscreen = False

while True:
    ret, frame = cap.read()
    if not ret: break

    # Flip the frame horizontally for a "Mirror" effect
    frame = cv2.flip(frame, 1)

    # Calculate FPS
    curr_time = time.time()
    fps = 1 / (curr_time - prev_time) if (curr_time - prev_time) > 0 else 0
    prev_time = curr_time

    # Process
    image_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
    results = pose.process(image_rgb)

    if results.pose_landmarks:
        processor.landmarks = results.pose_landmarks
        frame, sound = processor.process(frame)
        
        if sound: print(f"🔊 {sound}")

    # Draw FPS
    cv2.putText(frame, f"FPS: {int(fps)}", (20, 50), 
                cv2.FONT_HERSHEY_SIMPLEX, 1.0, (0, 255, 0), 2)

    # Show Frame
    cv2.imshow(window_name, frame)
    
    key = cv2.waitKey(1) & 0xFF
    if key == ord('q'): break
    elif key == ord('f'):
        is_fullscreen = not is_fullscreen
        prop = cv2.WINDOW_FULLSCREEN if is_fullscreen else cv2.WINDOW_NORMAL
        cv2.setWindowProperty(window_name, cv2.WND_PROP_FULLSCREEN, prop)

cap.release()
cv2.destroyAllWindows()