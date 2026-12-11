import SwiftUI
import Foundation
import SquashAnalyzerCore

/// Serializes UI edits with durable writes, mirroring `CoachSessionView`. A
/// failed save keeps the live match on screen and blocks further edits until
/// retry succeeds.
public struct RefereeSessionView: View {
    let store: any RefereeMatchStore
    let playerStore: any PlayerProfileStore
    /// Player photos for the scoreboard; nil shows the plain avatar
    let photoStore: (any PlayerPhotoStore)?
    /// Picking a photo when adding a player from "Kies speler"
    let filePicker: (any PlayerFilePicker)?
    @State private var photos: [String: Data] = [:]
    let onExit: @MainActor () -> Void
    /// The platform share sheet, for "Deel score"
    let shareText: ((String) -> Void)?
    @Environment(\.dismiss) private var dismiss
    /// Competitie: after a finished match on a match day, ask which partij it is
    let teamMatchStore: (any TeamMatchStore)?
    /// Instellingen from the referee header (nil hides the gear), as in `CoachSessionView`
    let settings: SettingsContext?
    /// The finished matches, for the head-to-head at Kies speler (nil shows none)
    let historyStore: (any MatchHistoryStore)?
    @State private var showingSettings = false
    /// A match started for a partij of a team match (see `CoachSessionView`)
    @State private var activeTarget: TeamTarget?
    @State private var linkCandidate: TeamMatch? = nil
    @State private var linkAsked = false
    @State private var match: RefereeMatch? = nil
    @State private var pending: RefereeMatch? = nil
    @State private var showingSetup = false
    /// The session's writes, one at a time (SessionSaver, T19): points save in
    /// the background, finishing waits for a save that is still running
    @State private var saver = SessionSaver(busy: true)

    public init(store: any RefereeMatchStore, playerStore: any PlayerProfileStore, photoStore: (any PlayerPhotoStore)? = nil, filePicker: (any PlayerFilePicker)? = nil, shareText: ((String) -> Void)? = nil,
                settings: SettingsContext? = nil,
                teamMatchStore: (any TeamMatchStore)? = nil, teamTarget: TeamTarget? = nil,
                historyStore: (any MatchHistoryStore)? = nil,
                onExit: @escaping @MainActor () -> Void) {
        self.historyStore = historyStore
        self.settings = settings
        self.teamMatchStore = teamMatchStore
        _activeTarget = State(initialValue: teamTarget)
        self.shareText = shareText
        self.store = store
        self.playerStore = playerStore
        self.photoStore = photoStore
        self.filePicker = filePicker
        self.onExit = onExit
    }

    public var body: some View {
        ZStack {
            SharedColors.background.ignoresSafeArea()
            if let match {
                RefereeScoringView(match: match, shareText: shareText, photos: photos,
                                   onSettings: settings == nil ? nil : { showingSettings = true },
                                   onMatchChanged: { changed in
                    persist(changed, exit: false)
                }, onExit: { requestExit(match) })
                .disabled(saver.busy || saver.failed)
            } else if let pending {
                ResumePromptCard(message: pending.resumeMessage,
                                 onResume: { resume(pending) },
                                 onNew: { startFresh(abandoning: pending) },
                                 onCancel: { close() })
                .disabled(saver.busy || saver.failed)
            } else if showingSetup {
                MatchSetupView(playerStore: playerStore, mode: .referee, photoStore: photoStore, filePicker: filePicker,
                               teamMatchStore: teamMatchStore,
                               historyStore: historyStore, leagueFetcher: settings?.leagueFetcher,
                               teamMatchId: activeTarget?.teamMatchId, teamSlot: activeTarget?.slot ?? 1,
                               onCancel: { close() }) { choice in
                    startNewMatch(choice)
                }
                .disabled(saver.busy || saver.failed)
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
            // The daily usage count: the referee part was used today
            await AppUsage.shared.used(AppUsagePart.referee)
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
                            await TeamMatchSupport.linkOnMatchDay(referee: match, team: candidate, slot: slot,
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

    /// "Sluiten" after the match: on a match day of Mijn team first ask whether
    /// it belongs to the team match (once); then save and go home
    private func requestExit(_ value: RefereeMatch) {
        // Started for a partij: a finished match goes straight into it
        if let teamTarget = activeTarget, let teamMatchStore, value.isMatchOver {
            Task { @MainActor in
                await TeamMatchSupport.link(referee: value, target: teamTarget, store: teamMatchStore)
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
    private func startFresh(abandoning old: RefereeMatch) {
        saver.start {
            try await store.abandon(old)
            if let teamMatchStore { await TeamMatchSupport.untrack(matchId: old.id, store: teamMatchStore) }
            pending = nil
            showingSetup = true
        }
    }

    /// "Hervat": the match goes on, and when it was started for a partij of a
    /// team match that coupling comes back (result, live page)
    private func resume(_ saved: RefereeMatch) {
        match = saved
        pending = nil
        MatchIdle.touch(saved.id, kind: MatchIdle.referee)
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
                if MatchIdle.isIdle(saved.id, kind: MatchIdle.referee) {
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
        let fresh = RefereeMatch(player1Name: choice.player1Name, player2Name: choice.player2Name, bestOf: choice.bestOf,
                                 startingServer: choice.startingServer,
                                 player1GamesBefore: choice.player1GamesBefore, player2GamesBefore: choice.player2GamesBefore)
        fresh.player1Id = choice.player1Id.flatMap { UUID(uuidString: $0) }
        fresh.player2Id = choice.player2Id.flatMap { UUID(uuidString: $0) }
        // "Weet ik nog niet": the first server is chosen on the scoring screen, after the warm-up
        fresh.firstServerOpen = choice.serverUnknown
        // Before the first rally, so no badge is ever worked out for it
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
        MatchIdle.touch(fresh.id, kind: MatchIdle.referee)
        saver.start { try await store.save(fresh) }
    }

    /// Saves `value`. A change while a save is running is saved right after
    /// it (with the latest state), never dropped.
    /// Saves `value` in the background; a change during a save is saved right
    /// after it with the latest state (SessionSaver)
    private func persist(_ value: RefereeMatch, exit: Bool) {
        MatchIdle.touch(value.id, kind: MatchIdle.referee)
        saver.save(exit: exit) { try await store.save(value) }
    }

    /// Both on purpose and idempotent: the parent closes the screen, dismiss closes the presentation (docs/bewuste-keuzes.md)
    @MainActor private func close() {
        onExit()
        dismiss()
    }
}
