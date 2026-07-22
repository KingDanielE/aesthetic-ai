import Foundation

public struct CaptureRequirements: Equatable, Sendable {
    public let targetAngles: [Double]
    public let maximumAngleError: Double
    public let distanceRange: ClosedRange<Double>
    public let maximumElevation: Double
    public let maximumAngularSpeed: Double
    public let ambientLightRange: ClosedRange<Double>
    public let minimumFaceQuality: Double

    public init(
        targetAngles: [Double],
        maximumAngleError: Double,
        distanceRange: ClosedRange<Double>,
        maximumElevation: Double,
        maximumAngularSpeed: Double,
        ambientLightRange: ClosedRange<Double>,
        minimumFaceQuality: Double
    ) {
        self.targetAngles = targetAngles.sorted()
        self.maximumAngleError = maximumAngleError
        self.distanceRange = distanceRange
        self.maximumElevation = maximumElevation
        self.maximumAngularSpeed = maximumAngularSpeed
        self.ambientLightRange = ambientLightRange
        self.minimumFaceQuality = minimumFaceQuality
    }

    public static let standard180 = CaptureRequirements(
        targetAngles: stride(from: -90.0, through: 90.0, by: 10.0).map { $0 },
        maximumAngleError: 4.75,
        distanceRange: 0.28...0.68,
        maximumElevation: 12,
        maximumAngularSpeed: 35,
        ambientLightRange: 200...3_000,
        minimumFaceQuality: 0.35
    )
}

public struct CaptureSample: Equatable, Sendable {
    public let angle: Double
    public let elevation: Double
    public let distance: Double
    public let angularSpeed: Double
    public let ambientLight: Double?
    public let faceQuality: Double
    public let isFaceTracked: Bool
    public let hasNeutralExpression: Bool

    public init(
        angle: Double,
        elevation: Double,
        distance: Double,
        angularSpeed: Double,
        ambientLight: Double?,
        faceQuality: Double,
        isFaceTracked: Bool,
        hasNeutralExpression: Bool
    ) {
        self.angle = angle
        self.elevation = elevation
        self.distance = distance
        self.angularSpeed = angularSpeed
        self.ambientLight = ambientLight
        self.faceQuality = faceQuality
        self.isFaceTracked = isFaceTracked
        self.hasNeutralExpression = hasNeutralExpression
    }
}

public enum CaptureIssue: String, Codable, Equatable, Sendable {
    case faceNotTracked
    case moveCloser
    case moveFarther
    case raisePhone
    case lowerPhone
    case moveSlower
    case improveLighting
    case neutralExpression
    case holdSteady
    case outsideArc
    case angleAlreadyCaptured

    public var instruction: String {
        switch self {
        case .faceNotTracked:
            "Center your face inside the guide"
        case .moveCloser:
            "Move the phone a little closer"
        case .moveFarther:
            "Move the phone a little farther away"
        case .raisePhone:
            "Raise the phone to eye level"
        case .lowerPhone:
            "Lower the phone to eye level"
        case .moveSlower:
            "Move more slowly"
        case .improveLighting:
            "Move into brighter, even light"
        case .neutralExpression:
            "Relax your face and keep your eyes open"
        case .holdSteady:
            "Hold steady for a moment"
        case .outsideArc:
            "Return toward your face"
        case .angleAlreadyCaptured:
            "Continue along the arc"
        }
    }
}

public struct CapturedAngle: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let targetAngle: Double
    public let measuredAngle: Double
    public let quality: Double
    public let capturedAt: Date

    public init(
        id: UUID = UUID(),
        targetAngle: Double,
        measuredAngle: Double,
        quality: Double,
        capturedAt: Date = Date()
    ) {
        self.id = id
        self.targetAngle = targetAngle
        self.measuredAngle = measuredAngle
        self.quality = quality
        self.capturedAt = capturedAt
    }
}

public enum CaptureOutcome: Equatable, Sendable {
    case accepted(CapturedAngle)
    case rejected(CaptureIssue)
}

public struct CaptureDecision: Equatable, Sendable {
    public let outcome: CaptureOutcome
    public let completedCount: Int
    public let totalCount: Int

    public var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }
}

public struct CoverageTracker: Equatable, Sendable {
    public let requirements: CaptureRequirements
    private var capturedByIndex: [Int: CapturedAngle] = [:]

    public init(requirements: CaptureRequirements = .standard180) {
        self.requirements = requirements
    }

    public var capturedAngles: [CapturedAngle] {
        capturedByIndex.values.sorted { $0.targetAngle < $1.targetAngle }
    }

    public var completedCount: Int {
        capturedByIndex.count
    }

    public var totalCount: Int {
        requirements.targetAngles.count
    }

    public var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }

    public var isComplete: Bool {
        completedCount == totalCount
    }

    public var missingAngles: [Double] {
        requirements.targetAngles.enumerated().compactMap { index, angle in
            capturedByIndex[index] == nil ? angle : nil
        }
    }

    public func issue(for sample: CaptureSample) -> CaptureIssue? {
        guard sample.isFaceTracked else { return .faceNotTracked }
        guard sample.distance >= requirements.distanceRange.lowerBound else { return .moveFarther }
        guard sample.distance <= requirements.distanceRange.upperBound else { return .moveCloser }

        if sample.elevation > requirements.maximumElevation {
            return .lowerPhone
        }

        if sample.elevation < -requirements.maximumElevation {
            return .raisePhone
        }

        guard sample.angularSpeed <= requirements.maximumAngularSpeed else { return .moveSlower }

        if let ambientLight = sample.ambientLight,
           !requirements.ambientLightRange.contains(ambientLight) {
            return .improveLighting
        }

        guard sample.hasNeutralExpression else { return .neutralExpression }
        guard sample.faceQuality >= requirements.minimumFaceQuality else { return .holdSteady }

        guard let target = nearestTarget(to: sample.angle),
              abs(target.angle - sample.angle) <= requirements.maximumAngleError else {
            return .outsideArc
        }

        guard capturedByIndex[target.index] == nil else { return .angleAlreadyCaptured }
        return nil
    }

    public mutating func evaluate(
        _ sample: CaptureSample,
        at date: Date = Date()
    ) -> CaptureDecision {
        if let issue = issue(for: sample) {
            return decision(.rejected(issue))
        }

        guard let target = nearestTarget(to: sample.angle) else {
            return decision(.rejected(.outsideArc))
        }

        let captured = CapturedAngle(
            targetAngle: target.angle,
            measuredAngle: sample.angle,
            quality: sample.faceQuality,
            capturedAt: date
        )
        capturedByIndex[target.index] = captured
        return decision(.accepted(captured))
    }

    public mutating func reset() {
        capturedByIndex.removeAll(keepingCapacity: true)
    }

    private func nearestTarget(to angle: Double) -> (index: Int, angle: Double)? {
        requirements.targetAngles.enumerated().min {
            abs($0.element - angle) < abs($1.element - angle)
        }.map { ($0.offset, $0.element) }
    }

    private func decision(_ outcome: CaptureOutcome) -> CaptureDecision {
        CaptureDecision(
            outcome: outcome,
            completedCount: completedCount,
            totalCount: totalCount
        )
    }
}
