import XCTest
import Foundation
@testable import SquashAnalyzerCore

// Coach per device (docs/voorstel-coachen-per-toestel.md): three levels from
// the available height and the memory, on Android only.
final class DeviceProfileTests: XCTestCase {

    private func android(memoryMB: Int = 0, lowMemory: Bool = false) -> DeviceProfile {
        let profile = DeviceProfile()
        profile.levelsOn = true
        profile.memoryMB = memoryMB
        profile.lowMemory = lowMemory
        return profile
    }

    func testWithoutDataEveryDeviceIsFull() {
        // iOS and the package tests fill nothing in
        let profile = DeviceProfile()
        XCTAssertEqual(profile.level(availableHeight: 0.0), CoachSupportLevel.full)
        XCTAssertEqual(profile.level(availableHeight: 500.0), CoachSupportLevel.full)
        XCTAssertEqual(profile.currentLevel, CoachSupportLevel.full)
    }

    func testLevelsStayOffUntilSwitchedOn() {
        let profile = DeviceProfile()
        profile.memoryMB = 2800
        profile.lowMemory = true
        XCTAssertEqual(profile.level(availableHeight: 500.0), CoachSupportLevel.full)
    }

    func testTheHeightBoundaries() {
        let profile = android(memoryMB: 8000)
        XCTAssertEqual(profile.level(availableHeight: 705.0), CoachSupportLevel.full)
        XCTAssertEqual(profile.level(availableHeight: 704.0), CoachSupportLevel.limited)
        XCTAssertEqual(profile.level(availableHeight: 600.0), CoachSupportLevel.limited)
        XCTAssertEqual(profile.level(availableHeight: 599.0), CoachSupportLevel.minimal)
    }

    func testAnUnknownHeightLeavesOnlyTheMemory() {
        XCTAssertEqual(android(memoryMB: 8000).level(availableHeight: 0.0), CoachSupportLevel.full)
        XCTAssertEqual(android(memoryMB: 2800).level(availableHeight: 0.0), CoachSupportLevel.minimal)
        XCTAssertEqual(android().level(availableHeight: 0.0), CoachSupportLevel.full)
    }

    func testTheMemoryBoundary() {
        // "3 GB" and less is minimal; "4 GB" (reports a little under 4096) is not
        XCTAssertEqual(android(memoryMB: 3583).level(availableHeight: 800.0), CoachSupportLevel.minimal)
        XCTAssertEqual(android(memoryMB: 3584).level(availableHeight: 800.0), CoachSupportLevel.full)
        XCTAssertEqual(android(memoryMB: 3700).level(availableHeight: 800.0), CoachSupportLevel.full)
        // Unknown memory does not count against the device
        XCTAssertEqual(android(memoryMB: 0).level(availableHeight: 800.0), CoachSupportLevel.full)
    }

    func testAndroidsLowMemoryFlagIsMinimal() {
        XCTAssertEqual(android(memoryMB: 8000, lowMemory: true).level(availableHeight: 800.0), CoachSupportLevel.minimal)
    }

    func testTheHeaviestLevelWins() {
        // A short screen and little memory: minimal, not limited
        XCTAssertEqual(android(memoryMB: 2800).level(availableHeight: 650.0), CoachSupportLevel.minimal)
    }

    func testTheDevicesOfTheProposal() {
        // Heights as measured on the emulator (docs/toestellentest.md)
        XCTAssertEqual(android(memoryMB: 2800).level(availableHeight: 784.0), CoachSupportLevel.minimal) // Galaxy A13, 3 GB
        XCTAssertEqual(android(memoryMB: 3700).level(availableHeight: 784.0), CoachSupportLevel.full)    // Galaxy A13, 4 GB
        XCTAssertEqual(android(memoryMB: 7500).level(availableHeight: 701.0), CoachSupportLevel.limited) // Galaxy A57, display zoom
        XCTAssertEqual(android(memoryMB: 7500).level(availableHeight: 720.0), CoachSupportLevel.full)    // OnePlus Nord 3
        XCTAssertEqual(android(memoryMB: 7500).level(availableHeight: 668.0), CoachSupportLevel.limited) // profile Klein, 360 x 740
        XCTAssertEqual(android(memoryMB: 7500).level(availableHeight: 568.0), CoachSupportLevel.minimal) // 360 x 640
    }

    func testAForcedLevelOverridesTheDevice() {
        let profile = DeviceProfile()
        profile.forcedLevel = CoachSupportLevel.minimal
        XCTAssertEqual(profile.level(availableHeight: 900.0), CoachSupportLevel.minimal)
        profile.forcedLevel = CoachSupportLevel.full
        profile.levelsOn = true
        profile.memoryMB = 2000
        XCTAssertEqual(profile.level(availableHeight: 500.0), CoachSupportLevel.full)
    }

    func testTheCurrentLevelUsesTheMeasuredHeight() {
        let profile = android(memoryMB: 8000)
        XCTAssertEqual(profile.currentLevel, CoachSupportLevel.full)
        profile.measuredHeight = 650.0
        XCTAssertEqual(profile.currentLevel, CoachSupportLevel.limited)
    }

    func testABuildSettingGivesALevel() {
        XCTAssertEqual(DeviceProfile.parseLevel("minimal"), CoachSupportLevel.minimal)
        XCTAssertEqual(DeviceProfile.parseLevel(" Limited "), CoachSupportLevel.limited)
        XCTAssertEqual(DeviceProfile.parseLevel("full"), CoachSupportLevel.full)
        XCTAssertNil(DeviceProfile.parseLevel(""))
        XCTAssertNil(DeviceProfile.parseLevel(nil))
        XCTAssertNil(DeviceProfile.parseLevel("$(SQUASH_COACH_LEVEL)"))
    }

    func testOnlyAMinimalDeviceChangesTheEntryMode() {
        let detailed = CoachInputMode.detailed.rawValue
        let simple = CoachInputMode.simple.rawValue
        XCTAssertEqual(DeviceProfile.entryMode(stored: detailed, level: CoachSupportLevel.full, keepsDetailed: false), CoachInputMode.detailed)
        XCTAssertEqual(DeviceProfile.entryMode(stored: detailed, level: CoachSupportLevel.limited, keepsDetailed: false), CoachInputMode.detailed)
        XCTAssertEqual(DeviceProfile.entryMode(stored: detailed, level: CoachSupportLevel.minimal, keepsDetailed: false), CoachInputMode.simple)
        XCTAssertEqual(DeviceProfile.entryMode(stored: simple, level: CoachSupportLevel.minimal, keepsDetailed: false), CoachInputMode.simple)
        // A match already coached in Uitgebreid goes on the way it was
        XCTAssertEqual(DeviceProfile.entryMode(stored: detailed, level: CoachSupportLevel.minimal, keepsDetailed: true), CoachInputMode.detailed)
    }

    func testTheHeightBoundaryIsTheCompactCoachScreen() {
        // CoachScoringView.compactEntryHeight (UI) is the same 705
        XCTAssertEqual(DeviceProfile.limitedHeight, 705.0)
    }
}
