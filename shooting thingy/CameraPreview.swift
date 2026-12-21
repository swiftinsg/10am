import SwiftUI
import AVFoundation
import Vision
import UIKit

class CameraPreviewView: UIView {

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
    }

    // MARK: - Skeleton Drawing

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
                    x: a.x,
                    y: 1 - a.y
                )
            )

            let endPoint = cameraLayer.layerPointConverted(
                fromCaptureDevicePoint: CGPoint(
                    x: b.x,
                    y: 1 - b.y
                )
            )

            path.move(to: startPoint)
            path.addLine(to: endPoint)
        }

        // Draw individual joints.
        for point in joints.values {

            let location = cameraLayer.layerPointConverted(
                fromCaptureDevicePoint: CGPoint(
                    x: point.x,
                    y: 1 - point.y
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

// MARK: - SwiftUI Wrapper

struct CameraPreview: UIViewRepresentable {

    let session: AVCaptureSession

    let joints: [
        VNHumanBodyPoseObservation.JointName: CGPoint
    ]

    func makeUIView(context: Context) -> CameraPreviewView {

        let view = CameraPreviewView()

        view.cameraLayer.session = session

        return view
    }

    func updateUIView(
        _ uiView: CameraPreviewView,
        context: Context
    ) {

        uiView.cameraLayer.session = session

        uiView.updateSkeleton(joints: joints)
    }
}
