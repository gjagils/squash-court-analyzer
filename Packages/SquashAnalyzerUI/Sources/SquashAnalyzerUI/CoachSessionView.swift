import SwiftUI
import Foundation
import SquashAnalyzerCore

/// Serializes UI edits with durable writes. A failed save keeps the live match
/// on screen and blocks further edits until retry succeeds.
public struct CoachSessionView: View {
    let store: any CoachMatchStore
    let playerStore: any PlayerProfileStore
    /// Player photos for the scoreboard; nil shows the plain avatar
    let photoStore: (any PlayerPhotoStore)?
    /// Picking a photo when adding a player from "Kies speler"
    let filePicker: (any PlayerFilePicker)?
    @State private var photos: [String: Data] = [:]
    let onExit: @MainActor () -> Void
    /// AI Coach in the game analysis; nil hides the AI part
    let aiCoach: AICoachContext?
    /// The platform share sheet, for "Deel score" and the game summary
    let shareText: ((String) -> Void)?
    /// Afgeronde wedstrijden from the coach header; nil hides the button
    let historyStore: (any MatchHistoryStore)?
    /// Instellingen from the coach header (nil hides the button)
    let settings: SettingsContext?
    @State private var showingHistory = false
    @State private var showingSettings = false
    /// Competitie: after a finished match on a match day, ask which partij it is
    let teamMatchStore: (any TeamMatchStore)?
    /// A match started for a partij of a team match: names to start with, and
    /// the finished match goes into that partij without asking
    @State private var activeTarget: TeamTarget?
    @State private var linkCandidate: TeamMatch? = nil
    @State private var linkAsked = false
    @Environment(\.dismiss) private var dismiss
    @State private var match: Match? = nil
    @State private var pending: Match? = nil
    @State private var showingSetup = false
    /// Uitgebreid or Eenvoudig coachen, asked once over the first setup
    @AppStorage(CoachInputMode.storageKey) private var inputSetting = CoachInputMode.detailed.rawValue
    @AppStorage(CoachInputMode.askedKey) private var inputModeAsked = false
    /// What this device gets of Coach (docs/voorstel-coachen-per-toestel.md): from the
    /// memory at once, from the height as soon as the setup has measured it
    @State private var deviceLevel = DeviceProfile.shared.currentLevel
    @State private var deviceLevelKnown = false
    /// The level the explanation was last shown for, so it comes once per level
    @AppStorage(CoachDeviceText.noticeKey) private var noticeLevel = ""
    /// The session's writes, one at a time (SessionSaver, T19): points save in
    /// the background, finishing waits for a save that is still running
    @State private var saver = SessionSaver(busy: true)

    public init(store: any CoachMatchStore, playerStore: any PlayerProfileStore, photoStore: (any PlayerPhotoStore)? = nil, filePicker: (any PlayerFilePicker)? = nil, aiCoach: AICoachContext? = nil,
                shareText: ((String) -> Void)? = nil, historyStore: (any MatchHistoryStore)? = nil, settings: SettingsContext? = nil,
                teamMatchStore: (any TeamMatchStore)? = nil, teamTarget: TeamTarget? = nil,
                onExit: @escaping @MainActor () -> Void) {
        self.store = store
        self.teamMatchStore = teamMatchStore
        _activeTarget = State(initialValue: teamTarget)
        self.historyStore = historyStore
        self.settings = settings
        self.shareText = shareText
        self.aiCoach = aiCoach
        self.playerStore = playerStore
        self.photoStore = photoStore
        self.filePicker = filePicker
        self.onExit = onExit
    }

    public var body: some View {
        ZStack {
            SharedColors.background.ignoresSafeArea()
            if let match {
                CoachScoringView(match: match, aiCoach: aiCoach, shareText: shareText, photos: photos, onMatchChanged: { changed in
                    persist(changed, exit: false)
                }, onAbandon: { finish(match, discard: false) }, onDiscard: { finish(match, discard: true) },
                onHistory: historyStore == nil ? nil : { showingHistory = true },
                onSettings: settings == nil ? nil : { showingSettings = true },
                onNewMatch: { startOver(match) },
                onExit: { requestExit(match) })
                .disabled(saver.busy || saver.failed)
            } else if let pending {
                ResumePromptCard(message: pending.resumeMessage,
                                 onResume: { resume(pending) },
                                 onNew: { startFresh(abandoning: pending) },
                                 onCancel: { close() })
                .disabled(saver.busy || saver.failed)
            } else if showingSetup {
                // Behind the setup, so it never takes a tap: the height for the device level
                GeometryReader { geometry in
                    Color.clear
                        .task(id: geometry.size.height) { measureDevice(height: Double(geometry.size.height)) }
                }
                MatchSetupView(playerStore: playerStore, mode: .coach, photoStore: photoStore, filePicker: filePicker,
                               teamMatchStore: teamMatchStore,
                               historyStore: historyStore, leagueFetcher: settings?.leagueFetcher,
                               teamMatchId: activeTarget?.teamMatchId, teamSlot: activeTarget?.slot ?? 1,
                               onCancel: { close() }) { choice in
                    startNewMatch(choice)
                }
                .disabled(saver.busy || saver.failed)
                if !inputModeAsked {
                    CoachInputModePrompt(level: deviceLevel) { mode in
                        inputSetting = mode.rawValue
                        inputModeAsked = true
                        // The prompt said it all: no separate explanation after it
                        noticeLevel = deviceLevel.rawValue
                    }
                } else if deviceLevel != CoachSupportLevel.full && noticeLevel != deviceLevel.rawValue {
                    // Someone who chose before this device got a level hears it once
                    CoachDeviceNotice(level: deviceLevel) { noticeLevel = deviceLevel.rawValue }
                }
            }
            if saver.busy || (saver.saving && saver.exitAfterSave) {
                ProgressView(match == nil && pending == nil && !showingSetup ? loc("Laden…") : loc("Even opslaan…"))
                    .padding(24).background(SharedColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            if saver.failed {
                VStack(spacing: 16) {
                    Text(match == nil ? loc("Wedstrijd kon niet worden geladen") : loc("Opslaan is niet gelukt"))
                        .font(.headline)
                    Text("Probeer het opnieuw. Je huidige invoer blijft in dit scherm staan.", bundle: textBundle)
                        .multilineTextAlignment(.center)
                    Button(loc("Opnieuw proberen")) {
                        if let match { persist(match, exit: saver.exitAfterSave) }
                        else { Task { await load() } }
                    }
                    // Every screen has a way out, also when saving or loading fails
                    Button(match == nil ? loc("Terug naar home") : loc("Sluiten zonder opslaan")) { close() }
                        .foregroundColor(SharedColors.textSecondary)
                }
                .foregroundColor(SharedColors.textPrimary)
                .padding(24).background(SharedColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16)).padding(20)
            }
        }
        .task {
            saver.onExit = { close() }
            ScreenAwake.set(true)
            // The daily usage count: the coach part was used today
            await AppUsage.shared.used(AppUsagePart.coach)
            photos = await PlayerPhotos.load(photoStore: photoStore, playerStore: playerStore)
            if match == nil && pending == nil && !showingSetup { await load() }
        }
        // The closure holds this view (and so the saver itself): let go once it is gone
        .onDisappear {
            saver.onExit = {}
            ScreenAwake.set(false)
            // "Stand op vergrendelscherm" ends with the scoring screen
            if let match { LiveShareSync.endLocal(matchId: match.id) }
        }
        .sheet(isPresented: $showingHistory) {
            if let historyStore {
                NavigationStack {
                    SharedMatchHistoryView(store: historyStore, aiCoach: aiCoach, shareText: shareText)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                CloseButton { showingHistory = false }
                            }
                        }
                }
            }
        }
        .sheet(isPresented: $showingSettings) {
            if let settings {
                SettingsSheet(settings: settings) { showingSettings = false }
            }
        }
        .sheet(isPresented: Binding(get: { linkCandidate != nil }, set: { if !$0 { linkCandidate = nil } })) {
            if let candidate = linkCandidate, let match {
                TeamMatchLinkPrompt(team: candidate, player1Name: match.player1Name, player2Name: match.player2Name) { slot, ownIsPlayer1 in
                    linkCandidate = nil
                    Task { @MainActor in
                        if let teamMatchStore {
                            await TeamMatchSupport.linkOnMatchDay(coach: match, team: candidate, slot: slot,
                                                                  ownIsPlayer1: ownIsPlayer1, store: teamMatchStore)
                        }
                        persist(match, exit: true)
                    }
                } onSkip: {
                    linkCandidate = nil
                    persist(match, exit: true)
                }
            }
        }
    }

    /// "Klaar" after the match: on a match day of Mijn team first ask whether
    /// it belongs to the team match (once); then save and go home
    private func requestExit(_ value: Match) {
        // Started for a partij: a finished match goes straight into it
        if let teamTarget = activeTarget, let teamMatchStore, value.isMatchOver {
            Task { @MainActor in
                await TeamMatchSupport.link(coach: value, target: teamTarget, store: teamMatchStore)
                persist(value, exit: true)
            }
            return
        }
        guard value.isMatchOver, !linkAsked, activeTarget == nil, let teamMatchStore else {
            persist(value, exit: true)
            return
        }
        linkAsked = true
        // Saved first: with an account the question also looks for a teammate's
        // live team match of today, which takes a moment (or a timeout)
        persist(value, exit: false)
        Task { @MainActor in
            if let candidate = await TeamFinding.matchDayCandidate(store: teamMatchStore),
               candidate.partijLinked(to: value.id.uuidString) == nil {
                linkCandidate = candidate
            } else {
                persist(value, exit: true)
            }
        }
    }

    /// "Nieuwe wedstrijd" on the resume question: the old one goes into
    /// Afgeronde wedstrijden as incomplete (an empty one is dropped), then setup
    private func startFresh(abandoning old: Match) {
        saver.start {
            if old.stopAction == .discard { try await store.discard(old) } else { try await store.abandon(old) }
            if let teamMatchStore { await TeamMatchSupport.untrack(matchId: old.id, store: teamMatchStore) }
            pending = nil
            showingSetup = true
        }
    }

    /// "Hervat": the match goes on, and when it was started for a partij of a
    /// team match that coupling comes back (result, live page)
    /// The device level, taken once from the first real height of the setup
    /// (a keyboard that opens later must not change it)
    private func measureDevice(height: Double) {
        if deviceLevelKnown || height <= 0.0 { return }
        DeviceProfile.shared.measuredHeight = height
        deviceLevel = DeviceProfile.shared.level(availableHeight: height)
        deviceLevelKnown = true
    }

    private func resume(_ saved: Match) {
        match = saved
        pending = nil
        MatchIdle.touch(saved.id, kind: MatchIdle.coach)
        guard activeTarget == nil, let teamMatchStore else { return }
        Task { @MainActor in
            if let target = await TeamMatchSupport.target(forMatchId: saved.id, store: teamMatchStore) {
                activeTarget = target
                target.bind(matchId: saved.id)
            }
        }
    }

    private func load() async {
        await saver.perform {
            if let saved = try await store.loadInProgress() {
                if MatchIdle.isIdle(saved.id, kind: MatchIdle.coach) {
                    // Not touched for an hour: kept as incomplete, straight to a new match
                    try await store.abandon(saved)
                    if let teamMatchStore { await TeamMatchSupport.untrack(matchId: saved.id, store: teamMatchStore) }
                    showingSetup = true
                } else {
                    pending = saved
                }
            } else {
                showingSetup = true
            }
        }
    }

    private func startNewMatch(_ choice: MatchSetupChoice) {
        showingSetup = false
        let fresh = Match()
        fresh.setupMatch(
            player1: choice.player1Name, player2: choice.player2Name, startingServer: choice.startingServer,
            player1CoachingFocus: choice.player1Focus, player2CoachingFocus: choice.player2Focus,
            player1GamesBefore: choice.player1GamesBefore, player2GamesBefore: choice.player2GamesBefore,
            player1Id: choice.player1Id.flatMap { UUID(uuidString: $0) },
            player2Id: choice.player2Id.flatMap { UUID(uuidString: $0) },
            bestOf: choice.bestOf
        )
        // Before the first point, so no badge is ever worked out for it
        PracticeMatches.shared.set(choice.isPractice, for: fresh.id)
        match = fresh
        // "Nee, gewone wedstrijd" at the start: the question after the match is not asked again
        linkAsked = choice.teamDeclined
        // A partij chosen at the start (or linked from Meer opties): the team match
        // must exist for the result to be linked, and a live one gets the state
        if let target = choice.teamTarget {
            activeTarget = target
        }
        activeTarget?.bind(matchId: fresh.id)
        if let target = activeTarget, let teamMatchStore {
            let teamMatch = choice.teamMatch
            let matchId = fresh.id
            Task { @MainActor in
                if let teamMatch { await TeamMatchSupport.storeForStart(teamMatch, store: teamMatchStore) }
                await TeamMatchSupport.track(target, matchId: matchId, store: teamMatchStore)
                // From the programme, with an account: now visible for the team, and the points go to its page
                if choice.teamShareAtStart,
                   let shared = await TeamFinding.shareAtStart(teamMatchId: target.teamMatchId, store: teamMatchStore) {
                    let onLive = target.onLive(shared)
                    if match?.id == matchId {
                        activeTarget = onLive
                        onLive.bind(matchId: matchId)
                    }
                }
            }
        }
        MatchIdle.touch(fresh.id, kind: MatchIdle.coach)
        saver.start { try await store.save(fresh) }
    }

    /// "Nieuwe wedstrijd" on the match-over card: the finished match is
    /// saved, then the setup screen opens, as on iOS
    private func startOver(_ value: Match) {
        // Waits for a point that is still being saved, then saves the final state
        saver.start {
            try await store.save(value)
            match = nil
            showingSetup = true
        }
    }

    /// "Opslaan als incompleet" or "Niet opslaan", then back home
    private func finish(_ value: Match, discard: Bool) {
        // Waits for a running save first: it must not bring the match back afterwards
        Task { @MainActor in
            let done = await saver.perform {
                if discard { try await store.discard(value) } else { try await store.abandon(value) }
            }
            if done {
                if let teamMatchStore { await TeamMatchSupport.untrack(matchId: value.id, store: teamMatchStore) }
                close()
            }
        }
    }

    /// Saves `value`. A change while a save is running is saved right after
    /// it (with the latest state), never dropped.
    /// Saves `value` in the background; a change during a save is saved right
    /// after it with the latest state (SessionSaver)
    private func persist(_ value: Match, exit: Bool) {
        MatchIdle.touch(value.id, kind: MatchIdle.coach)
        saver.save(exit: exit) { try await store.save(value) }
    }

    /// Both on purpose and idempotent: the parent closes the screen, dismiss closes the presentation (docs/bewuste-keuzes.md)
    @MainActor private func close() {
        onExit()
        dismiss()
    }
}

/// The texts about what a device gets of Coach, in one place for the prompt,
/// the coach screen and Instellingen
enum CoachDeviceText {
    /// The level the explanation was shown for (AppStorage)
    static let noticeKey = "coachDeviceNoticeLevel"

    static var title: String { loc("Coachen op dit toestel") }
    static var recommended: String { loc("Aanbevolen op dit toestel") }
    static var tightFit: String { loc("Op dit scherm werkt Eenvoudig het prettigst. Uitgebreid kan, maar past krap.") }
    static var unavailable: String { loc("Uitgebreid coachen is niet beschikbaar op dit type toestel.") }
    static var simpleWorks: String { loc("Eenvoudig werkt wel: wie scoort en waar.") }
    static var restWorks: String { loc("Scheidsrechter, Live delen en de teamwedstrijd werken op dit toestel volledig.") }
}

/// The one or two lines a limited or minimal device gets under the choice
struct CoachDeviceLines: View {
    let level: CoachSupportLevel

    var body: some View {
        VStack(spacing: 8) {
            if level == CoachSupportLevel.minimal {
                line(CoachDeviceText.unavailable + " " + CoachDeviceText.simpleWorks, color: SharedColors.textPrimary)
            } else {
                line(CoachDeviceText.tightFit, color: SharedColors.textPrimary)
            }
            line(CoachDeviceText.restWorks, color: SharedColors.textSecondary)
        }
    }

    private func line(_ text: String, color: Color) -> some View {
        Text(text)
            .font(SharedFonts.system(13, weight: .medium, design: .rounded))
            .foregroundColor(color)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// "Hoe wil je coachen?": once, over the first coach setup. Both ways with
/// what they ask per point; the choice stays in Instellingen → Coachen.
/// On a limited device Eenvoudig is the recommended one; a minimal device
/// only gets Eenvoudig, with the reason.
struct CoachInputModePrompt: View {
    let level: CoachSupportLevel
    let onChoose: (CoachInputMode) -> Void

    init(level: CoachSupportLevel = CoachSupportLevel.full, onChoose: @escaping (CoachInputMode) -> Void) {
        self.level = level
        self.onChoose = onChoose
    }

    var body: some View {
        ZStack {
            SharedColors.background.opacity(0.85).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    Text("Hoe wil je coachen?", bundle: textBundle)
                        .font(SharedFonts.system(20, weight: .bold, design: .rounded))
                        .foregroundColor(SharedColors.textPrimary)
                        .multilineTextAlignment(.center)
                    option(CoachInputMode.simple, icon: "mappin")
                    if level != CoachSupportLevel.minimal {
                        option(CoachInputMode.detailed, icon: "list.bullet.clipboard")
                    }
                    if level != CoachSupportLevel.full {
                        CoachDeviceLines(level: level)
                    }
                    if level != CoachSupportLevel.minimal {
                        Text("Je kunt dit altijd wijzigen in Instellingen → Coachen.", bundle: textBundle)
                            .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                            .foregroundColor(SharedColors.textMuted)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(22)
                .background(SharedColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(SharedColors.accent.opacity(0.4), lineWidth: 1))
                .padding(.horizontal, 20)
                .padding(.vertical, 40)
            }
        }
    }

    private func option(_ mode: CoachInputMode, icon: String) -> some View {
        Button { onChoose(mode) } label: {
            HStack(alignment: .top, spacing: 12) {
                AppSymbol(icon, size: 20, color: SharedColors.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.title.uppercased())
                        .font(SharedFonts.system(14, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(SharedColors.accent)
                    if level == CoachSupportLevel.limited && mode == CoachInputMode.simple {
                        TagChip(CoachDeviceText.recommended, color: SharedColors.support)
                    }
                    Text(mode.explanation)
                        .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                        .foregroundColor(SharedColors.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(SharedColors.accent.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(SharedColors.accent.opacity(0.4), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// "Coachen op dit toestel": once for someone who chose a way of coaching
/// before this device got a level. Says what changes here and that the rest
/// of the app works in full; nothing to choose.
struct CoachDeviceNotice: View {
    let level: CoachSupportLevel
    let onClose: () -> Void

    var body: some View {
        ZStack {
            SharedColors.background.opacity(0.85).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    Text(CoachDeviceText.title)
                        .font(SharedFonts.system(20, weight: .bold, design: .rounded))
                        .foregroundColor(SharedColors.textPrimary)
                        .multilineTextAlignment(.center)
                    CoachDeviceLines(level: level)
                    if level != CoachSupportLevel.minimal {
                        Text("Je kunt dit altijd wijzigen in Instellingen → Coachen.", bundle: textBundle)
                            .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                            .foregroundColor(SharedColors.textMuted)
                            .multilineTextAlignment(.center)
                    }
                    Button { onClose() } label: {
                        Text("OK", bundle: textBundle)
                            .font(SharedFonts.system(15, weight: .bold, design: .rounded))
                            .foregroundColor(SharedColors.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(SharedColors.accent.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(SharedColors.accent.opacity(0.4), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(22)
                .background(SharedColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(SharedColors.accent.opacity(0.4), lineWidth: 1))
                .padding(.horizontal, 20)
                .padding(.vertical, 40)
            }
        }
    }
}
