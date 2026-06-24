class FakeLandmark:
    def __init__(self, x=0.5, y=0.5, z=0.0, visibility=1.0):
        self.x = x
        self.y = y
        self.z = z
        self.visibility = visibility


class FakeLandmarkContainer:
    def __init__(self, landmarks):
        self.landmark = landmarks


def build_fake_pose_landmarks(
    face_vis=1.0,
    left_shoulder_vis=1.0,
    right_shoulder_vis=1.0,
    left_elbow_vis=1.0,
    right_elbow_vis=1.0,
    left_hip_vis=1.0,
    right_hip_vis=1.0,
    left_knee_vis=1.0,
    right_knee_vis=1.0,
    left_ankle_vis=1.0,
    right_ankle_vis=1.0,
):
    points = [FakeLandmark() for _ in range(33)]

    points[0] = FakeLandmark(0.50, 0.12, 0.0, face_vis)

    # Left side.
    points[11] = FakeLandmark(0.35, 0.24, 0.0, left_shoulder_vis)
    points[13] = FakeLandmark(0.34, 0.40, 0.0, left_elbow_vis)
    points[15] = FakeLandmark(0.33, 0.58, 0.0, left_elbow_vis)
    points[23] = FakeLandmark(0.36, 0.52, 0.0, left_hip_vis)
    points[25] = FakeLandmark(0.37, 0.70, 0.0, left_knee_vis)
    points[27] = FakeLandmark(0.38, 0.88, 0.0, left_ankle_vis)
    points[31] = FakeLandmark(0.40, 0.95, 0.0, left_ankle_vis)

    # Right side.
    points[12] = FakeLandmark(0.65, 0.24, 0.0, right_shoulder_vis)
    points[14] = FakeLandmark(0.66, 0.40, 0.0, right_elbow_vis)
    points[16] = FakeLandmark(0.67, 0.58, 0.0, right_elbow_vis)
    points[24] = FakeLandmark(0.64, 0.52, 0.0, right_hip_vis)
    points[26] = FakeLandmark(0.63, 0.70, 0.0, right_knee_vis)
    points[28] = FakeLandmark(0.62, 0.88, 0.0, right_ankle_vis)
    points[32] = FakeLandmark(0.60, 0.95, 0.0, right_ankle_vis)

    return FakeLandmarkContainer(points)
