import ARKit
import SceneKit
import SwiftUI

struct ARFaceCameraView: UIViewRepresentable {
    @ObservedObject var controller: FaceCaptureController

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.scene = SCNScene()
        view.automaticallyUpdatesLighting = true
        view.rendersCameraGrain = false
        view.contentMode = .scaleAspectFill
        controller.attach(to: view.session)
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    static func dismantleUIView(_ uiView: ARSCNView, coordinator: Void) {
        uiView.session.pause()
    }
}
