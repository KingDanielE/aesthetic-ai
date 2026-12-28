# Aesthetic Camera

Aesthetic Camera is an iPhone-first prototype for guided, standardized aesthetic patient capture. A patient keeps their head neutral and moves the front-facing iPhone through a horizontal arc while the app validates coverage and automatically saves the best image for each angle.

The app stores separate standardized images and can optionally create an on-device STL scan from TrueDepth frames. It does not make measurements, diagnose conditions, or recommend treatment.

## Current prototype

- Native SwiftUI application for recent Face ID iPhones
- Front-camera face tracking with ARKit
- Nineteen target angles from `-90°` to `+90°`
- Live distance, elevation, speed, lighting, expression, and image-quality guidance
- Automatic capture of one selected image per angle
- Encrypted anonymous sessions stored only inside the app container
- Separate-image review ordered from left profile to right profile
- Face mesh, camera pose, intrinsics, and depth availability retained with capture metadata
- Optional TrueDepth fusion scan with local STL export inside the session

## Requirements

- The latest Xcode from the Mac App Store
- A recent Face ID iPhone for capture testing
- XcodeGen (`brew install xcodegen`)

AR face tracking is unavailable in the iOS Simulator, so the capture engine must be validated on a physical device.

## Open the project

```sh
xcodegen generate
open AestheticCamera.xcodeproj
```

In Xcode, select the `AestheticCamera` target, choose your Apple development team, connect a Face ID iPhone, and run the app.

## Core tests

The angle-coverage and quality-gating logic lives in a platform-independent Swift package:

```sh
cd Packages/AestheticCameraCore
swift test
```

## Privacy baseline

- Sessions use random IDs and contain no patient name or contact information.
- Images and metadata use iOS complete file protection.
- Session directories are excluded from device backups.
- Images are not written to Photos or iCloud.
- The app includes complete-session deletion.

This is an engineering baseline, not a legal or regulatory compliance certification.

## Repository layout

- `AestheticCamera/Camera` — ARKit session, image capture, and scan orchestration
- `AestheticCamera/Features` — onboarding, capture, review, and session UI
- `AestheticCamera/Scanner` — Objective-C++ InfiniTAM bridge and scanner core
- `AestheticCamera/Storage` — protected local persistence
- `Packages/AestheticCameraCore` — testable coverage and quality rules
- `docs` — capture and architecture decisions
