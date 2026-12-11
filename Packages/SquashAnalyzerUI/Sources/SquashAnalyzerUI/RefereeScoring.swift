import SwiftUI
import Foundation
import SquashAnalyzerCore

/// Shared Android referee screen. It keeps the same core controls as iOS:
/// tap a score for a rally, choose Links/Rechts for the server, call LET or
/// STROKE, undo mistakes, and continue after a finished game.
public struct RefereeScoringView: View {
    /// Observed, not owned: the session owns the match (a new match is a new value here)
    let match: RefereeMatch
    let onMatchChanged: (RefereeMatch) -> Void
    let onExit: @MainActor () -> Void
    let shareText: ((String) -> Void)?
    /// Instellingen from the header, in the top right corner as on the other screens (nil hides it)
    let onSettings: (() -> Void)?
    /// Photos of the picked players, by player id
    let photos: [String: Data]
    /// Sharing the stand during the match (the share icon in the header)
    @State private var sharingNow = false
    /// Badges earned in this match, worked out once when the match ends
    @State private var badgeEarnings: [MatchBadgeEarning] = []
    /// The game end whose result card was put aside ("Bekijk stand"); a new
    /// game end, or the same one after an undo and a new point, shows it again
    @State private var hiddenResult: String? = nil
    @State private var showingBadges = false
    /// 4.0: "Stuur naar speler" (a link to the match for the player's account)
    @State private var showingSendLink = false
    /// Namen aanpassen: the sheet with the two names (tap the names above the scores)
    @State private var editingNames = false

    public init(match: RefereeMatch, shareText: ((String) -> Void)? = nil, photos: [String: Data] = [:],
                onSettings: (() -> Void)? = nil,
                onMatchChanged: @escaping (RefereeMatch) -> Void, onExit: @escaping @MainActor () -> Void) {
        self.match = match
        self.onSettings = onSettings
        self.photos = photos
        self.shareText = shareText
        self.onMatchChanged = onMatchChanged
        self.onExit = onExit
    }

    public var body: some View {
        FontScaleCap { screen }
            // A match played for a partij of a live team match shows on the team page at once, not after the first point
            .task(id: match.id) {
                LiveShareSync.started(matchId: match.id, snapshot: match.liveSnapshot,
                                      photos: { [photo(Player.player1), photo(Player.player2)] })
            }
    }

    private var screen: some View {
        ZStack {
            GlowBackground()

            VStack(spacing: 12) {
                header
                gameHeader
                playerColumns
                actionGrid
                RefereeIntervalBar(match: match)
                undoButton
            }
            .padding(.bottom, 20)

            if match.isGameOver && hiddenResult != resultKey {
                resultCard
            }

            if sharingNow, let shareText {
                SharedMatchShareView(report: match.shareReport, player1Photo: photo(Player.player1), player2Photo: photo(Player.player2),
                                     shareText: shareText) {
                    sharingNow = false
                    // Back to the result card, as on iOS
                    if match.isMatchOver { hiddenResult = nil }
                }
            }

            Color.clear
                .frame(width: 0, height: 0)
                .task(id: match.isMatchOver) { badgeEarnings = computeBadgeEarnings() }

        }
        .sheet(isPresented: $editingNames) {
            PlayerNamesEditor(player1Name: match.player1Name, player2Name: match.player2Name,
                              player1Linked: match.player1Id != nil, player2Linked: match.player2Id != nil,
                              onSave: { name1, name2 in
                                  match.rename(player1: name1, player2: name2)
                                  editingNames = false
                                  matchChanged()
                              }, onCancel: { editingNames = false })
        }
    }

    // MARK: - Result card (as on iOS)

    private var resultKey: String {
        "\(match.currentGameNumber)-\(match.player1Score)-\(match.player2Score)"
    }

    private func photo(_ player: Player) -> Data? {
        PlayerPhotos.photo(in: photos, id: player == Player.player1 ? match.player1Id : match.player2Id, name: match.name(for: player))
    }

    private func computeBadgeEarnings() -> [MatchBadgeEarning] {
        guard match.isMatchOver else { return [] }
        return SharedMatchBadgesStrip.earnings(player1Id: match.player1Id, player1Name: match.player1Name,
                                        player2Id: match.player2Id, player2Name: match.player2Name,
                                        badgeInput: match.badgeInput)
    }

    /// Undo also forgets a hidden result card: winning the same point again
    /// gives the same score, and the card must show again
    private func undoLastPoint() {
        withAnimation(.easeInOut(duration: 0.15)) { match.undo() }
        hiddenResult = nil
        matchChanged()
    }

    @ViewBuilder
    private var resultCard: some View {
        if match.isMatchOver {
            MatchResultOverlay(
                result: MatchResult.refereeMatch(match),
                player1Photo: photo(Player.player1), player2Photo: photo(Player.player2),
                badgeEarnings: badgeEarnings, onBadges: { showingBadges = true },
                secondary: sendLinkButtons,
                primary: shareText == nil ? ResultButton(loc("Sluiten")) { close() }
                    : ResultButton(loc("Deel score")) { hiddenResult = resultKey; sharingNow = true },
                outlined: shareText == nil ? nil : ResultButton(loc("Sluiten")) { close() },
                onUndo: { undoLastPoint() }
            )
            .sheet(isPresented: $showingBadges) {
                SharedMatchBadgesSheet(earnings: badgeEarnings) { showingBadges = false }
            }
            .sheet(isPresented: $showingSendLink) {
                if let shareText {
                    SharedSendToPlayerSheet(names: [Player.player1: match.player1Name, Player.player2: match.player2Name],
                                            upload: { side in match.accountUpload(for: side) },
                                            shareText: shareText) { showingSendLink = false }
                }
            }
        } else {
            MatchResultOverlay(
                result: MatchResult.refereeGame(match),
                player1Photo: photo(Player.player1), player2Photo: photo(Player.player2),
                primary: ResultButton(loc("Volgende game")) {
                    withAnimation(.easeInOut(duration: 0.15)) { match.confirmNextGame() }
                    matchChanged()
                },
                onUndo: { undoLastPoint() },
                link: ResultButton(loc("Bekijk stand")) { hiddenResult = resultKey }
            )
        }
    }

    private var sendLinkButtons: [ResultButton] {
        guard Features.shared.playerAccount, shareText != nil, !PracticeMatches.shared.contains(match.id) else { return [] }
        return [ResultButton(loc("Stuur naar speler"), icon: "person.crop.circle") { showingSendLink = true }]
    }

    /// Save and send the new state to live viewers
    private func matchChanged() {
        onMatchChanged(match)
        LiveShareSync.send(matchId: match.id, snapshot: match.liveSnapshot, startedAt: match.matchStartedAt,
                           photos: { [photo(Player.player1), photo(Player.player2)] })
    }

    /// Sluiten and LIVE on the left, share and Instellingen on the right (the
    /// gear always last, in the top right corner like on the other screens),
    /// the title in the space between: "Scheidsrechter" is too long to sit in
    /// the exact middle next to LIVE, so it shrinks rather than overlaps
    private var header: some View {
        HStack(spacing: 8) {
            Button(action: close) {
                HStack(spacing: 6) {
                    AppSymbol("xmark", size: 13, color: SharedColors.textSecondary)
                    Text("Sluiten", bundle: textBundle).lineLimit(1)
                }
                .font(SharedFonts.system(14, weight: .medium, design: .rounded))
            }
            .foregroundColor(SharedColors.textSecondary)
            .fixedSize()
            Spacer(minLength: 4)
            Text("Scheidsrechter", bundle: textBundle)
                .font(PageTitleStyle.font)
                .foregroundColor(SharedColors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 4)
            // One share control (21 November 2026): where the score goes now
            // (TEAM or LIVE) and "Delen" with live for viewers and the score
            if shareText != nil {
                LiveShareButton(matchId: match.id, snapshot: { match.liveSnapshot },
                                photos: { [photo(Player.player1), photo(Player.player2)] }, share: shareText,
                                canGoLive: !match.isMatchOver, onShareScore: { sharingNow = true })
                    .fixedSize()
            }
            if let onSettings {
                Button(action: onSettings) {
                    AppSymbol("gearshape", size: 20, color: SharedColors.textSecondary)
                        .frame(width: 36, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(loc("Instellingen"))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private var gameHeader: some View {
        VStack(spacing: 4) {
            Text("GAME \(match.currentGameNumber)")
                .font(SharedFonts.system(10, weight: .medium, design: .rounded))
                .foregroundColor(SharedColors.textMuted)
                .tracking(2)
            // Each name gets half of the room, so the games sit exactly in the
            // middle (above the timeline) however long the names are. Tapping
            // the row corrects the names (a typo, or the real names after a
            // quick start with "Speler 1"); the pencil shows that, and an empty
            // box of the same width on the left keeps the games in the middle.
            Button { editingNames = true } label: {
                HStack(spacing: 8) {
                    Color.clear.frame(width: 14, height: 14)
                    Text(match.player1Name)
                        .foregroundColor(SharedColors.accent)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text("\(match.player1GamesWon) – \(match.player2GamesWon)")
                        .font(SharedFonts.system(22, weight: .bold, design: .rounded))
                        .foregroundColor(SharedColors.textPrimary)
                        .fixedSize()
                    Text(match.player2Name)
                        .foregroundColor(SharedColors.steelBlue)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    AppSymbol("pencil", size: 14, color: SharedColors.textMuted)
                }
                .font(SharedFonts.system(13, weight: .bold, design: .rounded))
                .padding(.horizontal, 16)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(loc("\(match.player1Name) \(match.player1GamesWon) – \(match.player2Name) \(match.player2GamesWon), namen aanpassen"))
            if !match.completedGames.isEmpty || match.firstGameNumber > 1 {
                // Plain small text, as on iOS
                HStack(spacing: 10) {
                    ForEach(1..<match.firstGameNumber, id: \.self) { number in
                        gameChip("G\(number): –", color: SharedColors.textMuted)
                    }
                    ForEach(match.completedGames) { game in
                        let color = game.winner == .player1 ? SharedColors.accent : SharedColors.steelBlue
                        gameChip("G\(game.number): \(game.player1Score)-\(game.player2Score)", color: color.opacity(0.75))
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func gameChip(_ text: String, color: Color) -> some View {
        Text(text)
            .font(SharedFonts.system(9, weight: .medium, design: .rounded))
            .foregroundColor(color)
    }

    private var playerColumns: some View {
        ZStack(alignment: .top) {
            HStack(alignment: .top, spacing: 0) {
                playerColumn(.player1)
                timeline
                playerColumn(.player2)
            }
            if match.lastDecision == RefereeDecision.letCall {
                letLabel
            }
        }
        .frame(maxHeight: .infinity)
    }

    /// A let belongs to neither player: in the middle, at the height just under
    /// the score boxes. An invisible copy of the column top sets that height.
    private var letLabel: some View {
        VStack(spacing: 8) {
            columnTop(.player1)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(0.0)
                .accessibilityHidden(true)
            decisionLabel(loc("Let · rally over"), second: nil, color: SharedColors.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .allowsHitTesting(false)
    }

    /// The referee's last let or stroke, until the next rally or undo. It covers
    /// nothing, so it can stay (it was a full-width black banner until 3.2).
    private func decisionLabel(_ first: String, second: String?, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(first)
                .lineLimit(1)
            if let second {
                Text(second)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .font(SharedFonts.system(12, weight: .bold, design: .rounded))
        .foregroundColor(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.45), lineWidth: 1))
    }

    private func playerColumn(_ player: Player) -> some View {
        // "Weet ik nog niet": nobody serves until the racket is spun
        let isServer = match.currentServer == player && !match.firstServerOpen
        let color = player == .player1 ? SharedColors.accent : SharedColors.steelBlue
        return VStack(spacing: 8) {
            // Its full height: the label below must not squeeze the score box
            columnTop(player)
                .fixedSize(horizontal: false, vertical: true)
            if match.lastDecision == RefereeDecision.stroke(player) {
                decisionLabel(loc("Stroke voor"), second: "\(match.name(for: player)) · +1",
                              color: player == .player1 ? SharedColors.accent : SharedColors.steelBlueLight)
                    .padding(.horizontal, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 12)
        .background(isServer ? color.opacity(0.05) : Color.clear)
    }

    /// Photo, name, service box and score box of a player
    private func columnTop(_ player: Player) -> some View {
        // "Weet ik nog niet": nobody serves until the racket is spun
        let isServer = match.currentServer == player && !match.firstServerOpen
        let color = player == .player1 ? SharedColors.accent : SharedColors.steelBlue
        let score = player == .player1 ? match.player1Score : match.player2Score
        let highlight = ServerHighlight(color: color, isServer: isServer)

        return VStack(spacing: 8) {
            PlayerAvatarPlaceholder(color: color, size: 48, active: isServer,
                                    photo: PlayerPhotos.photo(in: photos, id: player == Player.player1 ? match.player1Id : match.player2Id, name: match.name(for: player)))
            // Two lines at most in a fixed height: a long name ("Niels van
            // Sevenhoven") wraps instead of running past the column (Android
            // ignores minimumScaleFactor), and both score boxes stay level
            Text(match.name(for: player))
                .font(SharedFonts.system(14, weight: .bold, design: .rounded))
                .foregroundColor(highlight.name)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .padding(.horizontal, 8)

            ZStack {
                ServiceSideSelector(
                    side: match.serverSide,
                    preferredSide: match.preferredSide(for: player),
                    color: color,
                    compact: true,
                    disabled: match.isGameOver
                ) { side in
                    withAnimation(.easeInOut(duration: 0.15)) { match.overrideSide(to: side) }
                    matchChanged()
                }
                .opacity(isServer ? 1.0 : 0.0)
                .allowsHitTesting(isServer)
                // Invisible for the receiver: VoiceOver/TalkBack skip it too
                .accessibilityHidden(!isServer)
                // Before the first rally the service can still go to the other player
                if !isServer && match.canChangeFirstServer {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { match.changeFirstServer(to: player) }
                        matchChanged()
                    } label: {
                        Text("Serveert eerst?", bundle: textBundle)
                            .font(SharedFonts.system(12, weight: .semibold, design: .rounded))
                            .foregroundColor(color)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(color.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 999))
                            .overlay(RoundedRectangle(cornerRadius: 999).stroke(color.opacity(0.4), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(loc("\(match.name(for: player)) serveert eerst"))
                }
            }

            Button(action: {
                withAnimation(.easeInOut(duration: 0.15)) { match.awardPoint(to: player) }
                matchChanged()
            }) {
                VStack(spacing: 4) {
                    Text("\(score)")
                        .font(SharedFonts.system(76, weight: .bold, design: .rounded))
                        .foregroundColor(highlight.score)
                    Text("TIK = PUNT", bundle: textBundle)
                        .font(SharedFonts.system(9, weight: .medium, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundColor(highlight.caption)
                        .tracking(1.4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                // The receiver's card keeps a visible edge in its colour, so both
                // players have an equally solid place to tap (1 November 2026)
                .background(color.opacity(isServer ? 0.12 : 0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(isServer ? 0.5 : 0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(match.isGameOver || match.firstServerOpen)
            .accessibilityLabel(loc("Punt voor \(match.name(for: player))"))
            .padding(.horizontal, 10)
        }
    }

    private var timeline: some View {
        RefereeScoringTimeline(entries: match.pointHistory, server: match.currentServer)
    }

    private var actionGrid: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                actionButton("LET CALL", color: SharedColors.accent) { match.callLet(); matchChanged() }
                actionButton("LET CALL", color: SharedColors.coolBlue) { match.callLet(); matchChanged() }
            }
            HStack(spacing: 8) {
                actionButton("STROKE", color: SharedColors.warmRed) { match.callStroke(to: .player1); matchChanged() }
                    .accessibilityLabel(loc("Stroke voor \(match.player1Name)"))
                actionButton("STROKE", color: SharedColors.coolIndigo) { match.callStroke(to: .player2); matchChanged() }
                    .accessibilityLabel(loc("Stroke voor \(match.player2Name)"))
            }
            if match.isGameOver && !match.isMatchOver {
                Button(loc("VOLGENDE GAME")) {
                    withAnimation(.easeInOut(duration: 0.15)) { match.confirmNextGame() }
                    matchChanged()
                }
                .font(SharedFonts.system(14, weight: .bold, design: .rounded))
                .foregroundColor(SharedColors.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(SharedColors.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal, 16)
    }

    private func actionButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        // No let or stroke before the first server is chosen ("Weet ik nog niet")
        let off = match.isGameOver || match.firstServerOpen
        return Button(action: action) {
            Text(title)
                .font(SharedFonts.system(13, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundColor(off ? SharedColors.textMuted : color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(color.opacity(off ? 0.04 : 0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(off ? 0.08 : 0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(off)
    }


    private var undoButton: some View {
        Button(action: { undoLastPoint() }) {
            HStack(spacing: 8) {
                AppSymbol("arrow.uturn.backward", size: 16, color: match.canUndo ? SharedColors.textPrimary : SharedColors.textMuted)
                Text("Undo")
            }
            .font(SharedFonts.system(16, weight: .bold, design: .rounded))
            .foregroundColor(match.canUndo ? SharedColors.textPrimary : SharedColors.textMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(SharedColors.tint(match.canUndo ? 0.07 : 0.03))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(SharedColors.line(match.canUndo ? 0.15 : 0.06), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!match.canUndo)
        .padding(.horizontal, 16)
    }

    /// Only tells the session view; it closes once the save is done, so
    /// "Even opslaan…" and the retry card can show (no own dismiss here)
    @MainActor private func close() {
        onExit()
    }
}

/// The official intervals (3.2): "Start inspelen" before the first rally,
/// then the warm-up, the minute to the start of play and the 2 minutes
/// between games, counting down with "Half-time", "15 seconden" and "Time"
/// (`RefereeInterval`). The phone vibrates at each call. Ticks on its own, like
/// `RefereeTimers`, whose place it takes: one row of a fixed height, so the
/// buttons above it stay where they are when an interval starts or ends.
struct RefereeIntervalBar: View {
    let match: RefereeMatch
    @State private var now = Date()
    /// The last call that vibrated, so each call vibrates once
    @State private var calledKey = ""

    var body: some View {
        let interval = match.runningInterval(at: now)
        let call = interval?.call(at: now)
        var key = ""
        if let interval, let call { key = interval.kind.rawValue + "|" + call.rawValue }
        return Group {
            if let interval {
                running(interval, call: call)
            } else if match.isBeforeFirstRally && !match.isMatchOver {
                Button {
                    match.warmupStartedAt = Date()
                    now = Date()
                } label: {
                    HStack(spacing: 8) {
                        AppSymbol("timer", size: 13, color: SharedColors.accent)
                        Text("Start inspelen · 4:00", bundle: textBundle)
                            .font(SharedFonts.system(13, weight: .semibold, design: .rounded))
                            .foregroundColor(SharedColors.accent)
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(SharedColors.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
            } else {
                RefereeTimers(match: match)
            }
        }
        .frame(height: 52)
        .sensoryFeedback(.warning, trigger: calledKey)
        // Vibrate once at each call ("Half-time", "15 seconden", "Time")
        .task(id: key) { if !key.isEmpty { calledKey = key } }
        .task(id: match.isMatchOver) {
            while !Task.isCancelled && !match.isMatchOver {
                try? await Task.sleep(nanoseconds: 500_000_000)
                now = Date()
            }
        }
    }

    private func running(_ interval: RefereeInterval, call: RefereeCall?) -> some View {
        let left = interval.remaining(at: now)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title(interval.kind))
                    .font(SharedFonts.system(9, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(SharedColors.textMuted)
                Text(callText(call, kind: interval.kind))
                    .font(SharedFonts.system(13, weight: .bold, design: .rounded))
                    .foregroundColor(call == nil ? SharedColors.textSecondary : SharedColors.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 4)
            Text(RefereeInterval.clockText(left))
                .font(SharedFonts.system(26, weight: .bold, design: .rounded))
                #if !SKIP
                .monospacedDigit()
                #endif
                .foregroundColor(left <= 15 ? SharedColors.accent : SharedColors.textPrimary)
            if interval.kind == RefereeIntervalKind.warmup {
                Button {
                    // Warm-up done early: the minute to the start begins now
                    match.warmupStartedAt = Date().addingTimeInterval(-Double(RefereeIntervalKind.warmup.length))
                    now = Date()
                } label: {
                    Text("Klaar", bundle: textBundle)
                        .font(SharedFonts.system(12, weight: .semibold, design: .rounded))
                        .foregroundColor(SharedColors.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(SharedColors.accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(SharedColors.tint(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 24)
    }

    private func title(_ kind: RefereeIntervalKind) -> String {
        switch kind {
        case .warmup: return loc("INSPELEN")
        case .toStart: return loc("TOT DE START")
        case .betweenGames: return loc("PAUZE TUSSEN GAMES")
        }
    }

    private func callText(_ call: RefereeCall?, kind: RefereeIntervalKind) -> String {
        guard let call else {
            return kind == RefereeIntervalKind.warmup ? loc("Na 2 minuten wisselen van kant") : loc("Spelers klaar voor de start")
        }
        switch call {
        case .halfTime: return loc("Half-time: wissel van kant")
        case .fifteenSeconds: return loc("15 seconden")
        case .time: return loc("Time")
        }
    }
}

/// MATCH and GAME time, as on iOS. A view of its own: only this ticks every
/// second, not the whole referee screen (T18).
struct RefereeTimers: View {
    let match: RefereeMatch
    @State private var now = Date()

    var body: some View {
        let _ = now
        return HStack {
            AppSymbol("timer", size: 12, color: SharedColors.textMuted)
            timer("MATCH", match.matchDuration, alignment: .leading)
            Spacer()
            timer("GAME", match.currentGameDuration, alignment: .trailing)
            AppSymbol("timer", size: 12, color: SharedColors.textMuted)
        }
        .padding(.horizontal, 24)
        .task(id: match.isMatchOver) {
            while !Task.isCancelled && !match.isMatchOver {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                now = Date()
            }
        }
    }

    private func timer(_ label: String, _ seconds: TimeInterval, alignment: HorizontalAlignment) -> some View {
        let total = Int(seconds)
        let text = (total / 60 < 10 ? "0" : "") + "\(total / 60):" + (total % 60 < 10 ? "0" : "") + "\(total % 60)"
        return VStack(alignment: alignment, spacing: 1) {
            Text(label)
                .font(SharedFonts.system(8, weight: .medium, design: .rounded))
                .tracking(1)
                .foregroundColor(SharedColors.textMuted)
            Text(text)
                .font(SharedFonts.system(16, weight: .bold, design: .rounded))
                #if !SKIP
                .monospacedDigit()
                #endif
                .foregroundColor(SharedColors.textSecondary)
        }
        .accessibilityLabel(label == "MATCH" ? loc("Wedstrijdtijd \(text)") : loc("Gametijd \(text)"))
    }
}
