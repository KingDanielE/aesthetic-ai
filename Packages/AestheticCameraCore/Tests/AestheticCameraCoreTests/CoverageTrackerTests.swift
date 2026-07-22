import XCTest
@testable import AestheticCameraCore

final class CoverageTrackerTests: XCTestCase {
    func testStandardArcContainsNineteenTargets() {
        let tracker = CoverageTracker()

        XCTAssertEqual(tracker.totalCount, 19)
        XCTAssertEqual(tracker.missingAngles.first, -90)
        XCTAssertEqual(tracker.missingAngles.last, 90)
    }

    func testAcceptsAValidSampleIntoNearestTarget() {
        var tracker = CoverageTracker()

        let decision = tracker.evaluate(validSample(angle: 9.2))

        guard case let .accepted(capture) = decision.outcome else {
            return XCTFail("Expected a valid sample to be accepted")
        }
        XCTAssertEqual(capture.targetAngle, 10)
        XCTAssertEqual(decision.completedCount, 1)
        XCTAssertEqual(decision.progress, 1.0 / 19.0, accuracy: 0.0001)
    }

    func testRejectsDuplicateAngles() {
        var tracker = CoverageTracker()
        _ = tracker.evaluate(validSample(angle: 0))

        let duplicate = tracker.evaluate(validSample(angle: 1))

        XCTAssertEqual(duplicate.outcome, .rejected(.angleAlreadyCaptured))
        XCTAssertEqual(duplicate.completedCount, 1)
    }

    func testPrioritizesPositionAndQualityGuidance() {
        let tracker = CoverageTracker()

        XCTAssertEqual(
            tracker.issue(for: validSample(angle: 0, isFaceTracked: false)),
            .faceNotTracked
        )
        XCTAssertEqual(
            tracker.issue(for: validSample(angle: 0, distance: 0.8)),
            .moveCloser
        )
        XCTAssertEqual(
            tracker.issue(for: validSample(angle: 0, angularSpeed: 50)),
            .moveSlower
        )
        XCTAssertEqual(
            tracker.issue(for: validSample(angle: 0, hasNeutralExpression: false)),
            .neutralExpression
        )
    }

    func testCompletesWhenEveryTargetIsCaptured() {
        var tracker = CoverageTracker()

        for angle in CaptureRequirements.standard180.targetAngles {
            _ = tracker.evaluate(validSample(angle: angle))
        }

        XCTAssertTrue(tracker.isComplete)
        XCTAssertEqual(tracker.completedCount, 19)
        XCTAssertTrue(tracker.missingAngles.isEmpty)
    }

    private func validSample(
        angle: Double,
        elevation: Double = 0,
        distance: Double = 0.45,
        angularSpeed: Double = 12,
        ambientLight: Double? = 1_000,
        faceQuality: Double = 0.8,
        isFaceTracked: Bool = true,
        hasNeutralExpression: Bool = true
    ) -> CaptureSample {
        CaptureSample(
            angle: angle,
            elevation: elevation,
            distance: distance,
            angularSpeed: angularSpeed,
            ambientLight: ambientLight,
            faceQuality: faceQuality,
            isFaceTracked: isFaceTracked,
            hasNeutralExpression: hasNeutralExpression
        )
    }
}
