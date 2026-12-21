
import SwiftUI
import AVFoundation

class CameraManager: ObservableObject {
    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "camera.session")

    func startCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureCamera()

        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    self.configureCamera()
                }
            }

        default:
            print("Camera access denied")
        }
    }

    private func configureCamera() {
        sessionQueue.async {
            self.session.beginConfiguration()
            self.session.sessionPreset = .high

            guard let camera = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .back
            ),
            let input = try? AVCaptureDeviceInput(device: camera),
            self.session.canAddInput(input) else {
                self.session.commitConfiguration()
                return
            }

            self.session.addInput(input)

            self.session.commitConfiguration()
            self.session.startRunning()
        }
    }
}
