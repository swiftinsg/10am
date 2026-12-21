import SwiftUI
import AVFoundation
import Vision
import Combine
import UIKit

// MARK: - Main Test View

struct iPadCameraTestView: View {

    @StateObject private var camera = iPadTestCameraManager()

    var body: some View {

        ZStack {

            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {

                Text("iPad Camera + Vision Test")
                    .font(.title2.bold())
                    .foregroundStyle(.white)

                Text("Camera rotation: 180°")
                    .foregroundStyle(.green)

                GeometryReader { geometry in

                    iPadTestCameraPreview(
                        session: camera.session,
                        joints: camera.joints
                    )
                    .frame(
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
                    .clipped()
                }
                .aspectRatio(4 / 3, contentMode: .fit)
                .padding(.horizontal)

                Text(
                    camera.detectedBody
                    ? "Body detected"
                    : "No body detected"
                )
                .font(.headline)
                .foregroundStyle(
                    camera.detectedBody ? .green : .orange
                )

                Text("Stand in front of the camera and move your arms.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))

                Spacer()
            }
            .padding(.top, 20)
        }
        .onAppear {
            camera.startCamera()
        }
        .onDisappear {
            camera.stopCamera()
        }
    }
}

// MARK: - Camera Manager

final class iPadTestCameraManager: NSObject,
                                  ObservableObject,
                                  AVCaptureVideoDataOutputSampleBufferDelegate {

    let session = AVCaptureSession()

    @Published var joints: [
        VNHumanBodyPoseObservation.JointName: CGPoint
    ] = [:]

    @Published var detectedBody = false

    private let sessionQueue = DispatchQueue(
        label: "ipad.test.session"
    )

    private let visionQueue = DispatchQueue(
        label: "ipad.test.vision"
    )

    private var configured = false
    private var lastProcessedTime: TimeInterval = 0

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
            print("Camera permission denied")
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

    // MARK: - Configure Camera

    private func configureCamera() {

        sessionQueue.async {

            guard !self.configured else {
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                return
            }

            self.session.beginConfiguration()
            self.session.sessionPreset = .high

            guard let device = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .front
            ) else {

                print("Front camera unavailable")
                self.session.commitConfiguration()
                return
            }

            do {

                let input = try AVCaptureDeviceInput(
                    device: device
                )

                guard self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    return
                }

                self.session.addInput(input)

            } catch {

                print("Input error: \(error)")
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
                self.session.commitConfiguration()
                return
            }

            self.session.addOutput(output)

            self.session.commitConfiguration()

            self.configured = true

            self.session.startRunning()
        }
    }

    // MARK: - Process Camera Frames

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {

        let currentTime = ProcessInfo.processInfo.systemUptime

        // Approximately 6 frames per second.
        guard currentTime - lastProcessedTime >= 0.15 else {
            return
        }

        lastProcessedTime = currentTime

        detectBody(in: sampleBuffer)
    }

    // MARK: - Vision Body Detection

    private func detectBody(in sampleBuffer: CMSampleBuffer) {

        let request = VNDetectHumanBodyPoseRequest()

        let handler = VNImageRequestHandler(
            cmSampleBuffer: sampleBuffer,
            orientation: .down,
            options: [:]
        )

        do {

            try handler.perform([request])

            guard let observation = request.results?.first else {

                DispatchQueue.main.async {
                    self.joints = [:]
                    self.detectedBody = false
                }

                return
            }

            let recognizedPoints = try observation.recognizedPoints(.all)

            var newJoints: [
                VNHumanBodyPoseObservation.JointName: CGPoint
            ] = [:]

            for (joint, point) in recognizedPoints {

                if point.confidence > 0.3 {
                    newJoints[joint] = point.location
                }
            }

            DispatchQueue.main.async {

                self.joints = newJoints
                self.detectedBody = !newJoints.isEmpty
            }

        } catch {

            print("Vision error: \(error)")
        }
    }
}

// MARK: - Camera Preview

struct iPadTestCameraPreview: UIViewRepresentable {

    let session: AVCaptureSession

    let joints: [
        VNHumanBodyPoseObservation.JointName: CGPoint
    ]

    func makeUIView(context: Context) -> CameraPreviewTestUIView {

        let view = CameraPreviewTestUIView()

        view.cameraLayer.session = session

        return view
    }

    func updateUIView(
        _ uiView: CameraPreviewTestUIView,
        context: Context
    ) {

        uiView.cameraLayer.session = session

        uiView.updateSkeleton(joints: joints)
    }
}

// MARK: - Preview UIView

final class CameraPreviewTestUIView: UIView {

    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var cameraLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    private let skeletonLayer = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)

        cameraLayer.videoGravity = .resizeAspectFill

        skeletonLayer.strokeColor = UIColor.systemGreen.cgColor
        skeletonLayer.fillColor = UIColor.systemGreen.cgColor
        skeletonLayer.lineWidth = 4
        skeletonLayer.lineCap = .round
        skeletonLayer.lineJoin = .round

        cameraLayer.addSublayer(skeletonLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {

        super.layoutSubviews()

        cameraLayer.frame = bounds
        skeletonLayer.frame = bounds

        if let connection = cameraLayer.connection,
           connection.isVideoRotationAngleSupported(180) {

            connection.videoRotationAngle = 180
        }
    }

    // MARK: - Draw Skeleton

    func updateSkeleton(
        joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) {

        let path = UIBezierPath()

        let bones: [
            (
                VNHumanBodyPoseObservation.JointName,
                VNHumanBodyPoseObservation.JointName
            )
        ] = [
            (.neck, .root),
            (.neck, .leftShoulder),
            (.neck, .rightShoulder),
            (.leftShoulder, .leftElbow),
            (.leftElbow, .leftWrist),
            (.rightShoulder, .rightElbow),
            (.rightElbow, .rightWrist),
            (.leftShoulder, .leftHip),
            (.rightShoulder, .rightHip),
            (.leftHip, .rightHip),
            (.leftHip, .leftKnee),
            (.leftKnee, .leftAnkle),
            (.rightHip, .rightKnee),
            (.rightKnee, .rightAnkle)
        ]

        for (start, end) in bones {

            guard let a = joints[start],
                  let b = joints[end] else {
                continue
            }

            let startPoint = cameraLayer.layerPointConverted(
                fromCaptureDevicePoint: CGPoint(
                    x: 1 - a.x,
                    y: a.y
                )
            )

            let endPoint = cameraLayer.layerPointConverted(
                fromCaptureDevicePoint: CGPoint(
                    x: 1 - b.x,
                    y: b.y
                )
            )

            path.move(to: startPoint)
            path.addLine(to: endPoint)
        }

        for point in joints.values {

            let location = cameraLayer.layerPointConverted(
                fromCaptureDevicePoint: CGPoint(
                    x: 1 - point.x,
                    y: point.y
                )
            )

            path.append(
                UIBezierPath(
                    ovalIn: CGRect(
                        x: location.x - 5,
                        y: location.y - 5,
                        width: 10,
                        height: 10
                    )
                )
            )
        }

        skeletonLayer.path = path.cgPath
    }
}
