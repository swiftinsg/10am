
import Foundation
import Vision
import Combine
import CoreGraphics

enum Exercise: String, CaseIterable, Identifiable {
    case pushUps = "Push-ups"
    case sitUps = "Sit-ups"
    case gunRaises = "Gun Raises"

    var id: String { rawValue }
}

class ExerciseTracker: ObservableObject {

    @Published var selectedExercise: Exercise = .pushUps
    @Published private(set) var repetitions = 0
    @Published private(set) var status = "Waiting for body..."
    @Published private(set) var secondsRemaining = 30

    private enum MovementState {
        case waiting
        case lowered
        case holding
        case holdComplete
    }

    private var movementState: MovementState = .waiting
    private var holdStart: Date?

    private let holdDuration: TimeInterval = 30

    // MARK: - Main processing function

    func process(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) {
        guard !joints.isEmpty else {
            status = "Looking for body..."
            return
        }

        switch selectedExercise {
        case .pushUps:
            processPushUp(joints)

        case .sitUps:
            processSitUp(joints)

        case .gunRaises:
            processGunRaise(joints)
        }
    }

    // MARK: - Push-ups

    private func processPushUp(
        _ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) {
        guard let shoulder = joints[.leftShoulder],
              let elbow = joints[.leftElbow],
              let wrist = joints[.leftWrist] else {
            status = "Turn sideways to the camera"
            return
        }

        let angle = calculateAngle(
            shoulder,
            elbow,
            wrist
        )

        switch movementState {

        case .waiting:
            if angle > 150 {
                movementState = .lowered
                status = "Ready"
            }

        case .lowered:
            if angle < 95 {
                movementState = .holding
                status = "Push-up down"
            }

        case .holding:
            if angle > 150 {
                repetitions += 1
                movementState = .lowered
                status = "Push-up completed!"
            }

        default:
            movementState = .waiting
        }
    }

    // MARK: - Sit-ups

    private func processSitUp(
        _ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) {
        guard let shoulder = joints[.leftShoulder],
              let hip = joints[.leftHip],
              let knee = joints[.leftKnee] else {
            status = "Turn sideways to the camera"
            return
        }

        let angle = calculateAngle(
            shoulder,
            hip,
            knee
        )

        switch movementState {

        case .waiting:
            if angle > 145 {
                movementState = .lowered
                status = "Ready"
            }

        case .lowered:
            if angle < 105 {
                movementState = .holding
                status = "Sitting up"
            }

        case .holding:
            if angle > 145 {
                repetitions += 1
                movementState = .lowered
                status = "Sit-up completed!"
            }

        default:
            movementState = .waiting
        }
    }

    // MARK: - Gun raises

    private func processGunRaise(
        _ joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) {
        let leftRaised = isArmRaised(
            shoulder: joints[.leftShoulder],
            elbow: joints[.leftElbow],
            wrist: joints[.leftWrist]
        )

        let rightRaised = isArmRaised(
            shoulder: joints[.rightShoulder],
            elbow: joints[.rightElbow],
            wrist: joints[.rightWrist]
        )

        // Either arm can trigger the detection.
        let armsRaised = leftRaised || rightRaised

        switch movementState {

        case .waiting:
            if armsRaised {
                movementState = .holding
                holdStart = Date()
                secondsRemaining = 30
                status = "Hold your position!"
            } else {
                status = "Raise your arm"
            }

        case .holding:
            guard let start = holdStart else {
                resetMovement()
                return
            }

            let elapsed = Date().timeIntervalSince(start)

            secondsRemaining = max(
                0,
                30 - Int(elapsed)
            )

            if elapsed >= holdDuration {
                movementState = .holdComplete
                status = "30 seconds completed! Lower your arm."
            } else if !armsRaised {
                resetMovement()
                status = "Hold interrupted. Try again."
            }

        case .holdComplete:
            if !armsRaised {
                repetitions += 1
                resetMovement()
                status = "Gun raise completed!"
            }

        case .lowered:
            movementState = .waiting
        }
    }

    // MARK: - Arm detection

    private func isArmRaised(
        shoulder: CGPoint?,
        elbow: CGPoint?,
        wrist: CGPoint?
    ) -> Bool {

        guard let shoulder,
              let elbow,
              let wrist else {
            return false
        }

        let angle = calculateAngle(
            shoulder,
            elbow,
            wrist
        )

        // Vision coordinates have their origin at the bottom.
        let verticalDifference = wrist.y - shoulder.y

        // Arm should be relatively straight and near shoulder height.
        return angle > 145 &&
               verticalDifference > -0.12 &&
               verticalDifference < 0.18
    }

    // MARK: - Angle calculation

    private func calculateAngle(
        _ a: CGPoint,
        _ b: CGPoint,
        _ c: CGPoint
    ) -> Double {

        let radians = atan2(
            Double(c.y - b.y),
            Double(c.x - b.x)
        ) - atan2(
            Double(a.y - b.y),
            Double(a.x - b.x)
        )

        var degrees = abs(radians * 180 / .pi)

        if degrees > 180 {
            degrees = 360 - degrees
        }

        return degrees
    }

    // MARK: - Reset

    private func resetMovement() {
        movementState = .waiting
        holdStart = nil
        secondsRemaining = 30
    }

    func reset() {
        repetitions = 0
        resetMovement()
        status = "Waiting for body..."
    }
}
