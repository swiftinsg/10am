import SwiftUI
import AVFoundation
import Vision
import Combine

class CameraManager: NSObject, ObservableObject,
                     AVCaptureVideoDataOutputSampleBufferDelegate {

    let session = AVCaptureSession()

    @Published var joints: [
        VNHumanBodyPoseObservation.JointName: CGPoint
    ] = [:]

    private let visionQueue = DispatchQueue(label: "vision.queue")
    private let sessionQueue = DispatchQueue(label: "camera.session.queue")

    private var lastProcessedTime: TimeInterval = 0
    private var isConfigured = false

    // MARK: - Start Camera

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
            print("Camera permission not granted")
        }
    }

    // MARK: - Stop Camera

    func stopCamera() {
        sessionQueue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    // MARK: - Camera Configuration

    private func configureCamera() {
        sessionQueue.async {

            guard !self.isConfigured else {
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                return
            }

            self.session.beginConfiguration()
            self.session.sessionPreset = .high

            guard let camera =
                AVCaptureDevice.default(
                    .builtInWideAngleCamera,
                    for: .video,
                    position: .front
                ) ??
                AVCaptureDevice.default(
                    .builtInWideAngleCamera,
                    for: .video,
                    position: .back
                ) else {

                print("No camera found")
                self.session.commitConfiguration()
                return
            }

            do {
                let input = try AVCaptureDeviceInput(device: camera)

                guard self.session.canAddInput(input) else {
                    print("Cannot add camera input")
                    self.session.commitConfiguration()
                    return
                }

                self.session.addInput(input)

            } catch {
                print("Camera input error: \(error)")
                self.session.commitConfiguration()
                return
            }

            let output = AVCaptureVideoDataOutput()

            output.alwaysDiscardsLateVideoFrames = true

            output.setSampleBufferDelegate(
                self,
                queue: self.visionQueue
            )

            guard self.session.canAddOutput(output) else {
                print("Cannot add camera output")
                self.session.commitConfiguration()
                return
            }

            self.session.addOutput(output)

            self.session.commitConfiguration()

            self.isConfigured = true

            self.session.startRunning()
        }
    }

    // MARK: - Camera Frame Processing

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {

        let currentTime = ProcessInfo.processInfo.systemUptime

        // Process approximately 6 frames per second.
        guard currentTime - lastProcessedTime >= 0.15 else {
            return
        }

        lastProcessedTime = currentTime

        detectBody(in: sampleBuffer)
    }

    // MARK: - Body Detection

    private func detectBody(in sampleBuffer: CMSampleBuffer) {

        let request = VNDetectHumanBodyPoseRequest()

        let handler = VNImageRequestHandler(
            cmSampleBuffer: sampleBuffer,
            orientation: .up,
            options: [:]
        )

        do {
            try handler.perform([request])

            guard let observation = request.results?.first else {
                DispatchQueue.main.async {
                    self.joints = [:]
                }
                return
            }

            let recognizedPoints = try observation.recognizedPoints(.all)

            var detectedJoints: [
                VNHumanBodyPoseObservation.JointName: CGPoint
            ] = [:]

            for (joint, point) in recognizedPoints {
                if point.confidence > 0.3 {
                    detectedJoints[joint] = point.location
                }
            }

            DispatchQueue.main.async {
                self.joints = detectedJoints
            }

        } catch {
            print("Vision detection error: \(error)")
        }
    }
}
