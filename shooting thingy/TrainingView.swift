
import SwiftUI

struct TrainingView: View {

    @StateObject private var camera = CameraManager()

    @ObservedObject var tracker: ExerciseTracker

    var onFinish: () -> Void = {}

    @State private var finishCalled = false

    var body: some View {

        ZStack {

            CameraPreview(
                session: camera.session,
                joints: camera.joints
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {

                Text("Training")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer()

                VStack(spacing: 15) {

                    if tracker.isComplete {

                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 65))
                            .foregroundStyle(.green)

                        Text("Workout Complete!")
                            .font(.title.bold())

                        Text("Excellent work. All exercises completed.")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)

                    } else {

                        Text(tracker.selectedExercise.rawValue)
                            .font(.title.bold())

                        if tracker.selectedExercise == .gunRaises {

                            Text("\(tracker.secondsRemaining)")
                                .font(.system(size: 65, weight: .bold))
                                .monospacedDigit()

                            Text("Seconds remaining")
                                .font(.headline)

                        } else {

                            Text("\(tracker.repetitions)")
                                .font(.system(size: 65, weight: .bold))
                                .monospacedDigit()

                            Text("Repetitions")
                                .font(.headline)
                        }

                        Text(tracker.status)
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(25)
                .background(.black.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 25))
            }
            .padding()
        }

        .interactiveDismissDisabled(true)

        // MARK: Camera Lifecycle

        .onAppear {
            camera.startCamera()
        }

        .onDisappear {
            camera.stopCamera()
        }

        // MARK: Vision Updates

        .onChange(of: camera.joints) { _, newJoints in
            tracker.process(joints: newJoints)
        }

        // MARK: Automatic Completion

        .onChange(of: tracker.isComplete) { _, completed in

            guard completed && !finishCalled else {
                return
            }

            finishCalled = true

            onFinish()
        }
    }
}
