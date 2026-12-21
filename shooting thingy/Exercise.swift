
import Foundation
import Vision
import Combine
import CoreGraphics

enum Exercise: String, CaseIterable, Identifiable {
    case pushUps = "Push-ups"
    case gunRaises = "Gun Raises"

    var id: String {
        rawValue
    }
}

class ExerciseTracker: ObservableObject {

    @Published private(set) var selectedExercise: Exercise = .pushUps
    @Published private(set) var repetitions = 0
    @Published private(set) var status = "Waiting for body..."
    @Published private(set) var secondsRemaining = 30
    @Published private(set) var isComplete = false

    private var pushUpTarget = 1
    private var gunRaiseTarget = 1
    private var sessionStarted = false

    private enum MovementState {
        case waiting
        case lowered
        case holding
        case holdComplete
    }

    private var movementState: MovementState = .waiting
    private var holdStart: Date?

    private let holdDuration: TimeInterval = 30

    // MARK: - Start Session

    func startSession(
        pushUpTarget: Int,
        gunRaiseTarget: Int
    ) {
        guard !sessionStarted else { return }

        self.pushUpTarget = max(1, pushUpTarget)
        self.gunRaiseTarget = max(1, gunRaiseTarget)

        sessionStarted = true
        selectedExercise = .pushUps
        repetitions = 0
        isComplete = false
        resetMovement()
        status = "Waiting for body..."
    }

    // MARK: - Main Processing

    func process(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) {

        guard !isComplete else { return }

        guard !joints.isEmpty else {
            status = "Looking for body..."
            return
        }

        switch selectedExercise {

        case .pushUps:
            processPushUp(joints)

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

                if repetitions >= pushUpTarget {
                    moveToGunRaises()
                } else {
                    movementState = .lowered
                    status = "Push-up completed!"
                }
            }

        case .holdComplete:
            movementState = .waiting
        }
    }

    // MARK: - Move to Gun Raises

    private func moveToGunRaises() {

        selectedExercise = .gunRaises
        repetitions = 0

        resetMovement()

        status = "Push-ups complete! Begin gun raises."
    }

    // MARK: - Gun Raises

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

                if repetitions >= gunRaiseTarget {
                    completeSession()
                } else {
                    status = "Gun raise completed!"
                }
            }

        case .lowered:
            movementState = .waiting
        }
    }

    // MARK: - Complete Session

    private func completeSession() {

        isComplete = true
        status = "All exercises completed!"
        secondsRemaining = 0
    }

    // MARK: - Arm Detection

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

        let verticalDifference = wrist.y - shoulder.y

        return angle > 145 &&
               verticalDifference > -0.12 &&
               verticalDifference < 0.18
    }

    // MARK: - Angle Calculation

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

    // MARK: - Reset Movement

    private func resetMovement() {
        movementState = .waiting
        holdStart = nil
        secondsRemaining = 30
    }
}
