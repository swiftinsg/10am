
import SwiftUI
import AVFoundation

struct iPadCameraTestView: View {

    @StateObject private var camera = iPadTestCameraManager()
    @State private var rotation: CGFloat = 0

    private let rotations: [CGFloat] = [0, 90, 180, 270]

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            VStack(spacing: 20) {

                Text("iPad Camera Test")
                    .font(.title.bold())
                    .foregroundStyle(.white)

                Text("Rotation: \(Int(rotation))°")
                    .foregroundStyle(.white.opacity(0.8))

                GeometryReader { geometry in
                    ZStack {
                        iPadTestCameraPreview(
                            session: camera.session,
                            rotation: rotation
                        )
                        .frame(
                            width: geometry.size.width,
                            height: geometry.size.height
                        )
                        .clipped()
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(4 / 3, contentMode: .fit)
                .padding(.horizontal)

                HStack(spacing: 12) {
                    ForEach(rotations, id: \.self) { angle in
                        Button {
                            rotation = angle
                        } label: {
                            Text("\(Int(angle))°")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    rotation == angle
                                    ? Color.blue
                                    : Color.gray.opacity(0.4)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding(.horizontal)

                Text("Select a rotation and observe whether the camera image is upright.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Spacer()
            }
            .padding(.top, 20)
        }
        .onAppear {
            camera.startCamera()
        }
    }
}

// MARK: - Camera manager

final class iPadTestCameraManager: NSObject, ObservableObject {

    let session = AVCaptureSession()

    private let queue = DispatchQueue(label: "ipad.test.camera")
    private var configured = false

    func startCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {

        case .authorized:
            configure()

        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    self.configure()
                }
            }

        default:
            print("Camera permission denied")
        }
    }

    private func configure() {
        queue.async {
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
                let input = try AVCaptureDeviceInput(device: device)

                guard self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    return
                }

                self.session.addInput(input)

            } catch {
                print("Camera input error: \(error)")
                self.session.commitConfiguration()
                return
            }

            self.session.commitConfiguration()
            self.configured = true
            self.session.startRunning()
        }
    }
}

// MARK: - Camera preview

struct iPadTestCameraPreview: UIViewRepresentable {

    let session: AVCaptureSession
    let rotation: CGFloat

    func makeUIView(context: Context) -> UIView {
        let view = UIView()

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspect

        view.layer.addSublayer(preview)
        context.coordinator.previewLayer = preview

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        guard let preview = context.coordinator.previewLayer else {
            return
        }

        preview.frame = uiView.bounds

        if let connection = preview.connection,
           connection.isVideoRotationAngleSupported(rotation) {
            connection.videoRotationAngle = rotation
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var previewLayer: AVCaptureVideoPreviewLayer?
    }
}
