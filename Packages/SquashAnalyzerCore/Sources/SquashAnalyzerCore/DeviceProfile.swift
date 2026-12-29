import Foundation

/// How much of Coach a device gets (docs/voorstel-coachen-per-toestel.md,
/// Gerd-Jan, 29 December 2026). Android only: testers on older, smaller phones
/// could not keep up with the taps of Uitgebreid.
public enum CoachSupportLevel: String, CaseIterable {
    /// Nothing changes
    case full
    /// A short screen: Eenvoudig is recommended, Uitgebreid still possible
    case limited
    /// A very short screen or little memory: only Eenvoudig
    case minimal
}

/// What the app knows about the phone it runs on. The Android host fills it
/// once at launch (MainActivity); iOS and the package tests leave it empty,
/// which gives `CoachSupportLevel.full` everywhere.
public final class DeviceProfile: @unchecked Sendable {
    /// Below this height (dp between the system bars) the coach screen is
    /// compact; the same value as `CoachScoringView.compactEntryHeight`
    public static let limitedHeight: Double = 705.0
    /// Below this height the court no longer fits without scrolling
    /// (estimated from the layout, not yet measured on a device)
    public static let minimalHeight: Double = 600.0
    /// A phone sold as "3 GB" reports a little less and one of "4 GB" a little
    /// less than 4096: everything under 3.5 GB counts as 3 GB or less
    public static let minimalMemoryMB = 3584

    /// On for Android only; off means every device is `full`
    public var levelsOn = false
    /// Total memory in MB; 0 is unknown
    public var memoryMB = 0
    /// Android's own flag for a low-memory device (`ActivityManager.isLowRamDevice`)
    public var lowMemory = false
    /// A level to show whatever the device is (debug builds, for the emulator)
    public var forcedLevel: CoachSupportLevel? = nil
    /// The height a coach screen measured last, for screens that cannot
    /// measure themselves (Instellingen); 0 is unknown
    public var measuredHeight: Double = 0.0

    public init() {}

    /// The level for a screen with `availableHeight` dp between the system
    /// bars; 0 or less means the height is unknown and only memory counts.
    /// The heaviest level that applies wins.
    public func level(availableHeight: Double) -> CoachSupportLevel {
        if let forcedLevel { return forcedLevel }
        if !levelsOn { return CoachSupportLevel.full }
        if lowMemory { return CoachSupportLevel.minimal }
        if memoryMB > 0 && memoryMB < DeviceProfile.minimalMemoryMB { return CoachSupportLevel.minimal }
        if availableHeight > 0.0 && availableHeight < DeviceProfile.minimalHeight { return CoachSupportLevel.minimal }
        if availableHeight > 0.0 && availableHeight < DeviceProfile.limitedHeight { return CoachSupportLevel.limited }
        return CoachSupportLevel.full
    }

    /// The level with the height measured last (`measuredHeight`)
    public var currentLevel: CoachSupportLevel {
        return level(availableHeight: measuredHeight)
    }

    /// "full", "limited" or "minimal" from a build setting; anything else is nil
    public static func parseLevel(_ setting: String?) -> CoachSupportLevel? {
        guard let setting else { return nil }
        return CoachSupportLevel(rawValue: setting.trimmingCharacters(in: .whitespaces).lowercased())
    }

    /// The way a point is entered: the stored choice, except on a `minimal`
    /// device, where only Eenvoudig exists. `keepsDetailed` is a match that
    /// was already being coached in Uitgebreid: it goes on the way it was.
    public static func entryMode(stored: String, level: CoachSupportLevel, keepsDetailed: Bool) -> CoachInputMode {
        if level == CoachSupportLevel.minimal && !keepsDetailed { return CoachInputMode.simple }
        return CoachInputMode.from(stored: stored)
    }

    // Below the constants the init could use (Skip initialises statics top to bottom)
    public static let shared = DeviceProfile()
}
