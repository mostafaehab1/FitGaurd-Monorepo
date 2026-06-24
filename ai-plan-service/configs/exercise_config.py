# configs/exercise_config.py

EXERCISE_CONFIG = {
    
    # ---------------- ARM EXERCISES (Bicep/Tricep) ----------------
    
    "bicep_curl": {
        "type": "curl",              # Maps to CurlProcessor
        "display_name": "Standard Bicep Curl",
        "instructions": "Palms facing forward, elbows pinned to your sides, curl toward shoulders.",
        "default_weight": "10kg dumbbells",
        "landmarks": ["shoulder", "elbow", "wrist"],
        "thresholds": {
            "down_angle": 120,       # Arm Straight (> 120) for Start (s1)
            "up_angle": 90,          # Arm Bent (< 90) for Peak (s3)
            "error_elbow_drift": 40  # Max allowed elbow swing
        }
    },
    
    "hammer_curl": {
        "type": "curl",              # REUSE CurlProcessor
        "display_name": "Hammer Curl",
        "instructions": "Palms facing each other and thumbs up through the full rep.",
        "default_weight": "12kg dumbbells",
        "landmarks": ["shoulder", "elbow", "wrist"],
        "thresholds": {
            "down_angle": 130,       
            "up_angle": 80,
            "error_elbow_drift": 35
        }
    },
    # ---------------- HINGE EXERCISES (Deadlift/RDL) ----------------

    "deadlift": {
        "type": "hinge",             # Maps to HingeProcessor
        "display_name": "Deadlift / Hip Hinge",
        "instructions": "Push hips back, keep chest up, and return to a tall lockout.",
        "default_weight": "20kg barbell",
        "landmarks": ["shoulder", "hip", "knee", "ankle"],
        "thresholds": {
            # 1. STANDING (Start)
            # Hip angle should be open (~180). 
            # 160 allows for a slight bend/soft knees at the top.
            "start_angle": 160,      

            # 2. HINGE DEPTH (Bottom)
            # Hip angle closes as you bend over.
            # 110 degrees is a good hinge. < 100 is very deep (RDL).
            "depth_angle": 110,      

            # 3. SAFETY (Chest Up)
            # This measures how far your torso leans forward from vertical.
            # 90 = Parallel to floor. > 90 = Head below hips (Bad).
            # 85 is a safe limit to prevent rounding/collapsing.
            "max_torso_lean": 85     
        }

        
    },

    "kettlebell_swing": {
        "type": "hinge",             # Maps to HingeProcessor
        "display_name": "Kettlebell Swing",
        "instructions": "Drive from hips, keep arms relaxed, and snap hips to chest height.",
        "default_weight": "16kg kettlebell",
        "landmarks": ["shoulder", "hip", "knee", "ankle"],
        "thresholds": {
            # 1. STANDING (Top of Swing)
            # Hips extended, glutes squeezed. 160 allows for soft knees.
            "start_angle": 160,      

            # 2. HINGE DEPTH (Bottom of Swing)
            # Hips pushed back. 120 degrees is a solid hinge depth.
            "depth_angle": 120,      

            # 3. SAFETY (Chest Up)
            # Don't let the torso drop below horizontal (90 degrees).
            # 85 provides a safety buffer.
            "max_torso_lean": 85     
        }
    },
    # ---------------- LEG EXERCISES (Squat/Lunge) ----------------

"bodyweight_squat": {
        "type": "squat",
    "display_name": "Bodyweight Squat",
    "instructions": "Sit hips back and down, keep knees tracking over toes, and stand tall.",
    "default_weight": "Bodyweight",
        "landmarks": ["hip", "knee", "ankle", "shoulder"],
        "thresholds": {
            # START ANGLE: Set to 165
            # Why: Your video is 176. Setting this to 165 gives you a buffer 
            # for camera noise, but still requires you to stand mostly straight.
            "start_angle": 150,      
            
            # DEPTH ANGLE: Set to 75
            # Why: Your depth is 55 (excellent). 
            # 75 forces you to go deep, but isn't as impossible as 50.
            "depth_angle": 75,       
            
            # BACK LEAN: Set to 50
            # Why: Your lean is 44. 
            # 50 allows this safe lean. 35 would flag your good rep as "INCORRECT".
            "error_back_lean": 50,
            
            "error_knee_valgus": 0.85
        }
    },

    "leg_press_machine": {
        "type": "squat",             # REUSE SquatProcessor
        "machine_mode": True,        # Flag to switch logic (uses internal knee angle)
        "display_name": "Leg Press Machine",
        "instructions": "Lower with control until knees are bent, then press back without locking hard.",
        "default_weight": "60kg",
        "landmarks": ["hip", "knee", "ankle"],
        "thresholds": {
            "start_angle": 170,      # Legs straight
            "depth_angle": 90,       # Knees bent
            "error_back_lean": 999   # Ignore back lean on machine
        }
    },

    "lunge": {
        "type": "lunge",
        "display_name": "Alternating Lunge",
        "instructions": "Step back, lower until front knee is near 90 degrees, then drive up.",
        "default_weight": "Bodyweight or 8kg dumbbells",
        "landmarks": ["shoulder", "hip", "knee", "ankle"],
        "thresholds": {
            "start_angle": 165,
            "depth_angle": 85,
            "lean_thresh": 45
        }
    },

    # ---------------- PUSH EXERCISES (Chest/Shoulder) ----------------

    "pushup": {
        "type": "press",             # Maps to PressProcessor
        "display_name": "Push-Up",
        "instructions": "Maintain a straight line from shoulders to ankles and press fully at top.",
        "default_weight": "Bodyweight",
        "landmarks": ["shoulder", "elbow", "wrist", "hip", "ankle"],
        "thresholds": {
            "start_angle": 160,      # Elbow angle (Lockout/Top)
            "bottom_angle": 80,      # Elbow angle (Chest to floor)
            "error_hip_sag": 160     # Body line angle (Should be ~180)
        }
    },

    "chest_press_machine": {
        "type": "press",             # REUSE PressProcessor
        "machine_mode": True,
        "display_name": "Chest Press Machine",
        "instructions": "Press handles forward with control and avoid shrugging shoulders.",
        "default_weight": "40kg",
        "landmarks": ["shoulder", "elbow", "wrist"],
        "thresholds": {
            "start_angle": 150,      # Arms extended
            "bottom_angle": 80,      # Handles at chest
            "error_hip_sag": 0       # Ignore hips on machine
        }
    },

    # ---------------- PULL EXERCISES (Back/Lats) ----------------

    "lat_pulldown": {
        "type": "pull",              # Maps to PullProcessor
        "display_name": "Lat Pulldown",
        "instructions": "Pull elbows down toward ribs, chest tall, and avoid excessive lean back.",
        "default_weight": "35kg",
        "landmarks": ["shoulder", "elbow", "wrist", "hip"],
        "thresholds": {
            "contracted_angle": 50,  # Elbow angle (Bar at chest)
            "extended_angle": 150,   # Elbow angle (Arms up)
            "max_lean": 30           # Torso lean limit
        }
    },
    
    "seated_row": {
        "type": "pull",
        "display_name": "Seated Row",
        "instructions": "Lead with elbows and keep torso stable while pulling to your midline.",
        "default_weight": "30kg",
        "landmarks": ["shoulder", "elbow", "wrist", "hip"],
        "thresholds": {
            "contracted_angle": 70,  # Handles at stomach
            "extended_angle": 160,   # Arms straight
            "max_lean": 20           # Strict back form
        }
    },
    # ---------------- HOLD EXERCISES (Isometrics) ----------------

# ---------------- HOLD EXERCISES (Isometrics) ----------------

"plank": {
        "type": "hold",              # Maps to HoldProcessor
    "display_name": "Plank Hold",
    "instructions": "Keep a straight body line, brace core, and avoid hip sag.",
    "default_weight": "Bodyweight",
        "landmarks": ["shoulder", "hip", "ankle"],
        "thresholds": {
            "target_angle": 180,     # Straight body line
            "tolerance": 30          # Allowed error (+/- 15 deg)
        }
    },
    
    "wall_sit": {
        "type": "hold",
        "display_name": "Wall Sit",
        "instructions": "Back against wall, knees around 90 degrees, and hold steady.",
        "default_weight": "Bodyweight",
        "landmarks": ["hip", "knee", "ankle"],
        "thresholds": {
            "target_angle": 90,      # Knees at 90 degrees
            "tolerance": 15
        }
    }
    
    
}