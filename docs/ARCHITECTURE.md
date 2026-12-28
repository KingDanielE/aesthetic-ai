# Architecture

## Product boundary

The prototype creates a reproducible horizontal image sequence and can optionally generate an on-device STL scan from TrueDepth depth frames. It deliberately does not make measurements, perform aesthetic analysis, or make medical claims.

## Capture pipeline

1. `ARFaceTrackingConfiguration` starts a front-camera session and enables world tracking when the device supports it.
2. `ARFaceAnchor` supplies the face mesh, facial expression coefficients, and face transform.
3. The camera transform is converted into face-local coordinates.
4. The horizontal camera-to-face angle, elevation, distance, and angular speed are calculated for every frame.
5. Vision periodically evaluates face-capture quality.
6. `CoverageTracker` applies positioning and quality rules, then assigns eligible frames to the nearest uncaptured angle.
7. The accepted camera frame is encoded as a high-quality JPEG.
8. After all nineteen bins are complete, images and metadata are persisted together.

## Coverage model

The default scan contains nineteen bins from `-90°` through `+90°` in `10°` steps. A sample is eligible when it is close enough to an uncaptured target and passes the following gates:

- Face tracking is active
- Phone distance is within the supported arm-length range
- Phone elevation remains near eye level
- Angular movement stays below the speed threshold
- Ambient light is inside the configured range
- Eyes are open and expression is neutral
- Vision capture quality clears the minimum threshold

The constants are intentionally isolated in `CaptureRequirements.standard180` so physical-device testing can tune them without changing the UI or storage model.

## 3D future-proofing

Each accepted image stores:

- ARKit face mesh vertices and triangle topology
- Face and camera transforms
- Camera intrinsics and image resolution
- Whether synchronized TrueDepth data was available
- Measured horizontal angle, elevation, distance, and quality

Optional 3D reconstruction is handled by an Objective-C++ InfiniTAM bridge under `AestheticCamera/Scanner`. The Swift capture controller feeds available TrueDepth frames to the bridge while scan mode is active, then exports `model.stl` into the protected session directory.

A later validation pass must determine whether a single horizontal pass is sufficient or whether a second elevated pass is required for forehead, jaw, and under-chin coverage.

## Storage

Sessions are JSON metadata plus ordered JPEG files under Application Support. Files use complete data protection and the session directory is excluded from backup. No image leaves the device in the prototype.

## Known validation risks

- Face tracking near exact `±90°` profiles may require endpoint tuning or a Vision fallback.
- ARKit camera-frame resolution may be lower than a dedicated still-photo pipeline.
- Mirroring and anatomical left/right labels require physical-device calibration.
- Auto exposure and white balance must remain stable enough for repeatable before/after photography.
- Vision face quality needs threshold tuning across skin tones, lighting, and profile angles.
