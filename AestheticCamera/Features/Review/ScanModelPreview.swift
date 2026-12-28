import SceneKit
import SwiftUI

struct ScanModelPreview: View {
    let url: URL

    @State private var scene: SCNScene?

    var body: some View {
        Group {
            if let scene {
                SceneView(
                    scene: scene,
                    options: [.allowsCameraControl, .autoenablesDefaultLighting]
                )
                .frame(height: 280)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ProgressView("Loading 3D scan...")
                    .frame(maxWidth: .infinity)
                    .frame(height: 180)
                    .background(AppTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .task(id: url) {
            scene = STLSceneBuilder.scene(from: url)
        }
    }
}

private enum STLSceneBuilder {
    static func scene(from url: URL) -> SCNScene? {
        guard let data = try? Data(contentsOf: url),
              let geometry = binarySTLGeometry(from: data) else {
            return nil
        }

        geometry.firstMaterial?.diffuse.contents = UIColor.cyan
        geometry.firstMaterial?.specular.contents = UIColor.white
        geometry.firstMaterial?.lightingModel = .blinn

        let scene = SCNScene()
        let node = SCNNode(geometry: geometry)
        node.position = SCNVector3Zero
        node.eulerAngles = SCNVector3(Float.pi, 0, Float.pi / 2)
        node.scale = SCNVector3(10, 10, 10)
        scene.rootNode.addChildNode(node)

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zNear = 0.001
        cameraNode.camera?.zFar = 20
        cameraNode.position = SCNVector3(0, 0, 0.9)
        scene.rootNode.addChildNode(cameraNode)

        let lightNode = SCNNode()
        lightNode.light = SCNLight()
        lightNode.light?.type = .omni
        lightNode.position = SCNVector3(0.2, 0.4, 1.0)
        scene.rootNode.addChildNode(lightNode)

        return scene
    }

    private static func binarySTLGeometry(from data: Data) -> SCNGeometry? {
        guard data.count >= 84 else { return nil }

        let declaredTriangleCount = data.withUnsafeBytes { rawBuffer in
            rawBuffer.loadUnaligned(fromByteOffset: 80, as: UInt32.self)
        }
        let availableTriangleCount = (data.count - 84) / 50
        let triangleCount = min(Int(declaredTriangleCount), availableTriangleCount)
        guard triangleCount > 0 else { return nil }

        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var indices: [Int32] = []
        vertices.reserveCapacity(triangleCount * 3)
        normals.reserveCapacity(triangleCount * 3)
        indices.reserveCapacity(triangleCount * 3)

        for triangleIndex in 0..<triangleCount {
            let offset = 84 + triangleIndex * 50
            let normal = vector(in: data, offset: offset)

            for vertexIndex in 0..<3 {
                vertices.append(vector(in: data, offset: offset + 12 + vertexIndex * 12))
                normals.append(normal)
                indices.append(Int32(triangleIndex * 3 + vertexIndex))
            }
        }

        let vertexSource = SCNGeometrySource(vertices: vertices)
        let normalSource = SCNGeometrySource(normals: normals)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: [vertexSource, normalSource], elements: [element])
    }

    private static func vector(in data: Data, offset: Int) -> SCNVector3 {
        data.withUnsafeBytes { rawBuffer in
            SCNVector3(
                rawBuffer.loadUnaligned(fromByteOffset: offset, as: Float.self),
                rawBuffer.loadUnaligned(fromByteOffset: offset + 4, as: Float.self),
                rawBuffer.loadUnaligned(fromByteOffset: offset + 8, as: Float.self)
            )
        }
    }
}
