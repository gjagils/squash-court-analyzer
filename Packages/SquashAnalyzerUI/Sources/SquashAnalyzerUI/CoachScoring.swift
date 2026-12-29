import SwiftUI
import Foundation
import SquashAnalyzerCore

/// Shared scoreboard: same layout as iOS's own `ScoreboardView`, but with
/// `PlayerAvatarPlaceholder` instead of the SwiftData-backed `PlayerAvatar`
/// (no player photos yet on Android — same scope cut as phase 5's Spelers).
public struct SharedScoreboardView: View {
    let game: Game
    let match: Match?
    var onSelectPlayer: ((Player) -> Void)? = nil
    var onServiceChanged: () -> Void
    /// Photos of the picked players, by player id
    var photos: [String: Data] = [:]

    public init(game: Game, match: Match? = nil, photos: [String: Data] = [:], onServiceChanged: @escaping () -> Void = {},
                onSelectPlayer: ((Player) -> Void)? = nil) {
        self.game = game
        self.photos = photos
        self.match = match
        self.onSelectPlayer = onSelectPlayer
        self.onServiceChanged = onServiceChanged
    }

    private func photo(for player: Player) -> Data? {
        PlayerPhotos.photo(in: photos, id: player == Player.player1 ? match?.player1Id : match?.player2Id,
                           name: game.name(for: player))
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            playerScore(.player1)
            gameColumn
            playerScore(.player2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(SharedColors.tint(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(SharedColors.line(0.10), lineWidth: 1))
    }

    private var gameColumn: some View {
        VStack(spacing: 3) {
            Text("GAME \(match?.currentGameNumber ?? 1)")
                .font(SharedFonts.system(10, weight: .medium, design: .rounded))
                .foregroundColor(SharedColors.textMuted)
                .tracking(2)
            Text("\(match?.player1GamesWon ?? 0) – \(match?.player2GamesWon ?? 0)")
                .font(SharedFonts.system(22, weight: .bold, design: .rounded))
                .foregroundColor(SharedColors.textPrimary)
            Text("GAMES")
                .font(SharedFonts.system(8, weight: .medium, design: .rounded))
                .foregroundColor(SharedColors.textMuted)
                .tracking(1.5)

            pointsTimeline
                .padding(.top, 8)
        }
        .frame(width: 84)
        .padding(.top, 6)
    }

    /// Small version of the referee scoring line, as on iOS: newest rally on
    /// top under the "now" marker, player 1 pills left of the line, player 2
    /// right, each with the scorer's new score. The last five rallies.
    private var pointsTimeline: some View {
        let width = CGFloat(84)
        let rowHeight = CGFloat(15)
        let rows = 5
        var recent: [Point] = []
        for point in game.points.suffix(rows).reversed() { recent.append(point) }
        let serverColor = game.currentServer == Player.player1 ? SharedColors.accent : SharedColors.steelBlue

        return VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(serverColor.opacity(0.28))
                    .frame(width: 14, height: 14)
                    .blur(radius: 2)
                Circle()
                    .fill(serverColor)
                    .frame(width: 7, height: 7)
            }
            .frame(height: 14)
            ForEach(recent) { point in
                timelineRow(point, width: width, rowHeight: rowHeight)
            }
            Spacer(minLength: 0)
        }
        .frame(width: width, height: CGFloat(14) + CGFloat(rows) * rowHeight, alignment: .top)
        .background(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(colors: [serverColor.opacity(0.7), serverColor.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                .frame(width: 1)
                .padding(.top, 7)
        }
        .clipped()
    }

    private func timelineRow(_ point: Point, width: CGFloat, rowHeight: CGFloat) -> some View {
        let isLeft = point.scorer == Player.player1
        let color = isLeft ? SharedColors.accent : SharedColors.steelBlue
        let score = isLeft ? point.player1Score : point.player2Score
        let dotSize = CGFloat(8)
        let inner = width / CGFloat(2) - dotSize / CGFloat(2)
        return HStack(spacing: 0) {
            if isLeft {
                Spacer(minLength: 0)
                timelinePill("\(score)", color: color, dotOnRight: true, dotSize: dotSize)
                Color.clear.frame(width: inner)
            } else {
                Color.clear.frame(width: inner)
                timelinePill("\(score)", color: color, dotOnRight: false, dotSize: dotSize)
                Spacer(minLength: 0)
            }
        }
        .frame(width: width, height: rowHeight)
    }

    private func timelinePill(_ text: String, color: Color, dotOnRight: Bool, dotSize: CGFloat) -> some View {
        HStack(spacing: 2) {
            if !dotOnRight { timelineDot(color, dotSize) }
            Text(text)
                .font(SharedFonts.system(8, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
            if dotOnRight { timelineDot(color, dotSize) }
        }
        .padding(.leading, dotOnRight ? CGFloat(5) : CGFloat(2))
        .padding(.trailing, dotOnRight ? CGFloat(2) : CGFloat(5))
        .padding(.vertical, 1.5)
        .background(color)
        .clipShape(Capsule())
    }

    private func timelineDot(_ color: Color, _ size: CGFloat) -> some View {
        Circle()
            .fill(Color.white)
            .frame(width: size, height: size)
            .overlay(Circle().fill(color).frame(width: 3, height: 3))
    }

    // The score button must not contain the separate service-side buttons.
    // Nested buttons merge competing click actions in Android semantics.
    private func playerScore(_ player: Player) -> some View {
        playerColumn(player)
    }

    private func playerColumn(_ player: Player) -> some View {
        let color = player == .player1 ? SharedColors.accent : SharedColors.steelBlue
        let score = player == .player1 ? game.player1Score : game.player2Score
        let isServing = game.currentServer == player
        let isScoring = game.selectedPlayer == player
        let highlight = ServerHighlight(color: color, isServer: isServing)

        return VStack(spacing: 4) {
            // Avatar and name start a point too, as the whole column does on iOS
            Button(action: { onSelectPlayer?(player) }) {
                VStack(spacing: 4) {
                    PlayerAvatarPlaceholder(color: color, size: 34, active: isServing, photo: photo(for: player))
                    // Two lines at most in a fixed height, as on the referee screen
                    Text(game.name(for: player))
                        .font(SharedFonts.system(13, weight: .bold, design: .rounded))
                        .foregroundColor(highlight.name)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .padding(.horizontal, 6)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .disabled(game.isGameOver)

            ServiceSideSelector(
                side: game.serverSide,
                preferredSide: game.preferredSide(for: player),
                color: color,
                compact: true,
                disabled: game.isGameOver
            ) { side in
                withAnimation(.easeInOut(duration: 0.15)) { game.overrideSide(to: side) }
                onServiceChanged()
            }
            .opacity(isServing ? 1.0 : 0.0)
            .allowsHitTesting(isServing)
            // Invisible for the receiver: VoiceOver/TalkBack skip it too
            .accessibilityHidden(!isServing)

            Button(action: { onSelectPlayer?(player) }) {
                Text("\(score)")
                    .font(SharedFonts.system(52, weight: .bold, design: .rounded))
                    .foregroundColor(highlight.score)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .disabled(game.isGameOver)
            .accessibilityLabel(loc("Punt voor \(game.name(for: player))"))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(isScoring ? color.opacity(0.18) : (isServing ? color.opacity(0.06) : Color.clear))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(isScoring ? 0.7 : 0.0), lineWidth: 1))
    }
}


/// Coach mode's scoring screen, shared between iOS and Android. Reproduces
/// the app's "score-tap" flow (the default input mode — see
/// SquashAnalyzer/Views/ContentView.swift's `scoreTapStage`): tap a player's
/// score to start a point, then point type → zone (`CourtView`) → shot, one
/// step at a time in the middle of the screen.
///
/// Deliberately smaller than iOS's ContentView: no quick-entry mode, let
/// calls, coaching notes, badges, previous-game analysis, or share sheet —
/// this proves the core scoring loop works end to end on Android (state
/// machine + all three risky shared views + persistence), matching the scope
/// cut already made for phase 5's Spelers (no photos/badges/team-import).
public struct CoachScoringView: View {
    /// Observed, not owned: the session owns the match (a new match is a new value here)
    let match: Match
    let aiCoach: AICoachContext?
    let shareText: ((String) -> Void)?
    let onMatchChanged: (Match) -> Void
    /// Photos of the picked players, by player id
    let photos: [String: Data]
    /// "Bewaar en ga later verder": saved, resumed from the Coach tile
    let onExit: () -> Void
    /// "Opslaan als incompleet"
    let onAbandon: (() -> Void)?
    /// "Niet opslaan"
    let onDiscard: (() -> Void)?
    /// "Nieuwe wedstrijd" on the match-over card; nil shows "Klaar" (back home)
    let onNewMatch: (() -> Void)?
    /// Afgeronde wedstrijden and Instellingen from the header, as on iOS; nil hides the button
    let onHistory: (() -> Void)?
    let onSettings: (() -> Void)?
    @State private var showingStop = false
    @State private var showingLet = false
    @State private var showingComplete = false
    /// Badges earned in this match, worked out once when the match ends
    @State private var badgeEarnings: [MatchBadgeEarning] = []
    /// The finished game shown in the analysis sheet
    @State private var analysedGame: Game?
    @State private var showingAnalysis = false
    @State private var showingShare = false
    /// 4.0: "Stuur naar speler" (a link to the match for the player's account)
    @State private var showingSendLink = false
    @State private var showingBadges = false
    /// De coachkaart of the game just finished, from the result card
    @State private var showingCard = false
    /// Namen aanpassen: the sheet with the two names (the pencil under the scoreboard)
    @State private var editingNames = false
    /// 6 or 9 zones, a setting (Instellingen)
    @AppStorage(CourtLayout.storageKey) private var courtLayout = CourtLayout.six.rawValue
    /// Uitgebreid or Eenvoudig for the next point: the switch on this screen and Instellingen → Coachen
    @AppStorage(CoachInputMode.storageKey) private var inputSetting = CoachInputMode.detailed.rawValue
    /// What this device gets of Coach (Android: a short screen or little memory,
    /// docs/voorstel-coachen-per-toestel.md); set once the screen has a height
    @State private var deviceLevel = CoachSupportLevel.full
    @State private var deviceLevelKnown = false
    /// A match that came in coached in Uitgebreid goes on that way, also on a
    /// device that only offers Eenvoudig for a new match
    @State private var keepsDetailed = false
    /// "Uit de lucht" for the point being entered; off again after every point
    @State private var volley = false
    /// Down / Out / Service / Grond for an unforced error; cleared after every point

    public init(match: Match, aiCoach: AICoachContext? = nil, shareText: ((String) -> Void)? = nil,
                photos: [String: Data] = [:],
                onMatchChanged: @escaping (Match) -> Void, onAbandon: (() -> Void)? = nil, onDiscard: (() -> Void)? = nil,
                onHistory: (() -> Void)? = nil, onSettings: (() -> Void)? = nil, onNewMatch: (() -> Void)? = nil,
                onExit: @escaping () -> Void) {
        self.match = match
        self.onNewMatch = onNewMatch
        self.onHistory = onHistory
        self.onSettings = onSettings
        self.photos = photos
        self.onAbandon = onAbandon
        self.onDiscard = onDiscard
        self.aiCoach = aiCoach
        self.shareText = shareText
        self.onMatchChanged = onMatchChanged
        self.onExit = onExit
    }

    private var game: Game { match.currentGame }

    public var body: some View {
        FontScaleCap { screen }
            // A match played for a partij of a live team match shows on the team page at once, not after the first point
            .task(id: match.id) {
                // A saved match goes on the way it was left; a new one takes the setting
                if let mode = match.lastInputMode {
                    inputSetting = mode.rawValue
                    keepsDetailed = mode == CoachInputMode.detailed
                } else {
                    keepsDetailed = false
                }
                LiveShareSync.started(matchId: match.id, snapshot: match.liveSnapshot(),
                                      photos: { [photo(Player.player1), photo(Player.player2)] })
            }
    }

    /// Below this height (points, between the system bars) the scoreboard shrinks
    /// to one line while a point is entered, so the court and the choices keep room.
    /// Every current iPhone stays above it, and so does a OnePlus Nord 3 at large
    /// display (720 dp measured); a Galaxy A57 with display zoom (701 dp, competitie-avond
    /// 30 October) or an iPhone SE falls below it. Taller real status bars only lower
    /// both, so the value sits just above the A57. Was 740 until 7 November 2026.
    /// Core's `DeviceProfile.limitedHeight` is the same value: change them together.
    static let compactEntryHeight: CGFloat = 705
    /// Narrower than this (iPhone mini/SE, large display zoom) the title
    /// "Coach" gives way to Stop and LIVE in the header, which it overlapped
    static let narrowWidth: CGFloat = 380

    private var screen: some View {
        ZStack {
            GlowBackground()

            GeometryReader { geometry in
                // A short screen keeps the one-line scoreboard for the whole game:
                // switching between the full board and the line twice per point
                // made the screen jump (Samsung A13, 1 November 2026)
                screenColumn(compact: geometry.size.height < Self.compactEntryHeight
                             && !game.isGameOver && !match.isMatchOver,
                             narrow: geometry.size.width < Self.narrowWidth)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    // Once, with the first real height: a keyboard or a sheet must not change the level
                    .task(id: geometry.size.height) { measureDevice(height: Double(geometry.size.height)) }
            }

            if match.isMatchOver || game.isGameOver {
                resultCard
            }
            if showingLet {
                letOverlay
            }
            if showingStop {
                stopOverlay
            }
            if showingComplete {
                SharedCompleteResultView(match: match, onSave: { winners in
                    if match.completeResult(with: winners) {
                        showingComplete = false
                        // Saved and on to a new match, as on iOS
                        if let onNewMatch { onNewMatch() } else { matchChanged() }
                    }
                }, onCancel: { showingComplete = false })
            }
        }
        .task(id: match.isMatchOver) {
            badgeEarnings = computeBadgeEarnings()
        }
        .sheet(isPresented: $showingAnalysis) {
            SharedCoachDashboardView(match: match, game: analysedGame ?? game, aiCoach: aiCoach, shareText: shareText) {
                showingAnalysis = false
            }
        }
        .trackedCover(isPresented: $showingCard) {
            SharedCoachCardView(match: match, gameIndex: match.currentGameIndex,
                                player: CoachCard.focus(player1Id: match.player1Id, player2Id: match.player2Id, team: TeamRoster.ids())) {
                showingCard = false
            }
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

    private func screenColumn(compact: Bool, narrow: Bool) -> some View {
        VStack(spacing: compact ? CGFloat(8) : CGFloat(12)) {
            header(narrow: narrow)
            if compact {
                CompactScoreBar(game: game, match: match) { player in handleScoreTap(player) }
                    .padding(.horizontal, 20)
                // The service box of the full board, while no point is being entered
                if game.selectedPlayer == nil {
                    compactServiceSide
                        .padding(.horizontal, 24)
                }
            } else {
                SharedScoreboardView(game: game, match: match, photos: photos, onServiceChanged: { matchChanged() }) { player in handleScoreTap(player) }
                    .padding(.horizontal, 20)
            }

            HStack(spacing: 12) {
                RallyClock(game: game, hidden: game.isGameOver || match.isMatchOver)
                instructionText
                Spacer(minLength: 0)
                if !match.isMatchOver {
                    renameButton
                }
            }
            .padding(.horizontal, 24)
            // At least 28: with large text the clock and the instruction need more
            .frame(minHeight: 28)

            if match.isMatchOver || game.isGameOver {
                // The result card covers the screen (see resultCard)
                Spacer(minLength: 0)
            } else {
                scoreTapStage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            bottomActions
                .padding(.horizontal, 24)

            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
    }

    /// Who serves from which box, under the one-line scoreboard of a short screen
    private var compactServiceSide: some View {
        let server = game.currentServer
        let color = server == Player.player1 ? SharedColors.accent : SharedColors.steelBlue
        return HStack(spacing: 10) {
            Text(loc("\(game.name(for: server)) serveert"))
                .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                .foregroundColor(SharedColors.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            ServiceSideSelector(side: game.serverSide, preferredSide: game.preferredSide(for: server), color: color,
                                compact: true, disabled: game.isGameOver) { side in
                game.overrideSide(to: side)
                matchChanged()
            }
            .frame(maxWidth: 180)
        }
    }

    /// Correct a name during the match (a typo, or the real name after a quick
    /// start with "Speler 1"): the pencil under the scoreboard, next to the names
    private var renameButton: some View {
        Button { editingNames = true } label: {
            AppSymbol("pencil", size: 16, color: SharedColors.textSecondary)
                .frame(width: 32, height: 28)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("Namen aanpassen"))
    }

    // MARK: - Header

    private func header(narrow: Bool) -> some View {
        ZStack {
            Text("Coach")
                .opacity(narrow ? 0.0 : 1.0)
                .font(PageTitleStyle.font)
                .foregroundColor(SharedColors.textPrimary)
                .lineLimit(1)
            HStack {
                Button { requestStop() } label: {
                    HStack(spacing: 4) {
                        AppSymbol("xmark", size: 14, color: SharedColors.textSecondary)
                        Text("Stop").lineLimit(1)
                    }
                    .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                    .foregroundColor(SharedColors.textSecondary)
                }
                Spacer()
                // The share control on the right, as on the referee screen
                if !match.isMatchOver {
                    LiveShareButton(matchId: match.id, snapshot: { match.liveSnapshot() },
                                    photos: { [photo(Player.player1), photo(Player.player2)] }, share: shareText)
                }
                // The previous game's analysis while playing, from game 2 on (as on iOS)
                if match.currentGameIndex > 0 && !game.isGameOver && !match.isMatchOver {
                    Button {
                        analysedGame = match.games[match.currentGameIndex - 1]
                        showingAnalysis = true
                    } label: {
                        AppSymbol("magnifyingglass", size: 18, color: SharedColors.accent)
                            .frame(width: 36, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(loc("Analyse vorige game"))
                }
                if let onHistory {
                    Button(action: onHistory) {
                        AppSymbol("clock.arrow.circlepath", size: 20, color: SharedColors.textSecondary)
                            .frame(width: 36, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(loc("Afgeronde wedstrijden"))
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
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: - Instruction text

    private var instructionText: some View {
        Group {
            if match.isMatchOver || game.isGameOver {
                EmptyView()
            } else {
                switch game.scoringStep {
                case .selectPlayer:
                    Text(game.isStarted ? loc("Tik op de score van wie scoort") : loc("Tik START bij de eerste service"))
                        .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                        .foregroundColor(SharedColors.textSecondary)
                case .selectPointType:
                    Text("Hoe werd het punt gewonnen?", bundle: textBundle)
                        .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                        .foregroundColor(playerColor)
                case .selectErrorKind:
                    Text("Wat voor fout was het?", bundle: textBundle)
                        .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                        .foregroundColor(playerColor)
                case .selectZone:
                    Text("Tik op de baan waar het punt viel", bundle: textBundle)
                        .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                        .foregroundColor(playerColor)
                case .selectShot:
                    Text("Kies het type slag", bundle: textBundle)
                        .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                        .foregroundColor(playerColor)
                }
            }
        }
        // One line on every width: a second line took the court's room (Galaxy A57)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private var playerColor: Color {
        game.selectedPlayer == .player1 ? SharedColors.accent : SharedColors.steelBlue
    }

    // MARK: - Score-tap flow (staged middle area, mirrors ContentView.scoreTapStage)

    @ViewBuilder
    private var scoreTapStage: some View {
        switch game.scoringStep {
        case .selectPlayer:
            VStack {
                if !game.isStarted && !game.isGameOver && !match.isMatchOver {
                    Spacer(minLength: 0)
                    if match.canChangeFirstServer { firstServerPicker }
                    startButton
                } else if !game.points.isEmpty {
                    // The last three points as a quiet list in the empty middle,
                    // instead of one line under the buttons (1 November 2026)
                    lastPointsPanel
                }
                Spacer(minLength: 0)
                // Only between points, so a point is never half one way and half the other
                inputSwitch
            }
            .padding(.horizontal, 24)
        case .selectPointType:
            // Scrolls when the list does not fit (large text or display zoom)
            FitOrScroll {
                VStack(spacing: 8) {
                    ForEach(PointType.detailed) { type in
                        if !type.serverOnly || game.selectedPlayer == game.currentServer {
                            PointTypeButton(pointType: type, color: playerColor, compact: true) {
                                selectPointType(type)
                            }
                        }
                    }
                    cancelButton
                }
                .padding(.horizontal, 24)
            }
        case .selectErrorKind:
            // How the unforced error went wrong; no court for an unforced error
            FitOrScroll {
                VStack(spacing: 12) {
                    ErrorKindPicker(available: game.errorKindOptions(whenScoring: game.selectedPlayer ?? Player.player1),
                                    color: playerColor) { kind in
                        handleErrorKind(kind)
                    }
                    cancelButton
                }
                .padding(.horizontal, 24)
            }
        case .selectZone:
            // The court gets an exact size that fits above the cancel button,
            // but never smaller than a tappable court: then the stage scrolls
            GeometryReader { geometry in
                let court = CourtView.fittedSize(in: CGSize(width: geometry.size.width - 32,
                                                            height: max(geometry.size.height - 50, Self.minimumCourtHeight)))
                FitOrScroll {
                    VStack(spacing: 10) {
                        CourtView(isInteractive: true, selectedPlayer: game.selectedPlayer,
                                  layout: CourtLayout.from(stored: courtLayout)) { zone in
                            handleZoneTap(zone)
                        }
                        .frame(width: court.width, height: court.height)
                        cancelButton
                    }
                    .frame(width: geometry.size.width)
                }
            }
        case .selectShot:
            FitOrScroll {
                VStack(spacing: 12) {
                    if let zone = game.selectedZone {
                        Text(zone.title.uppercased())
                            .font(SharedFonts.system(11, weight: .medium, design: .rounded))
                            .foregroundColor(playerColor)
                            .tracking(1.5)
                    }
                    VolleyToggle(isOn: $volley, color: playerColor)
                    // The shots that fit the zone's row: 3 in a row, or 4 as 2×2.
                    // Two plain rows, not a nested ForEach (Skip mixes up captured
                    // values in nested loops, see docs/android-port.md).
                    let rows = ShotType.rows(ShotType.options(for: game.selectedZone))
                    if rows.count > 0 {
                        HStack(spacing: 12) {
                            ForEach(rows[0]) { shot in
                                ShotTypeButton(shotType: shot, color: playerColor) { handleShotTypeSelect(shot) }
                            }
                        }
                    }
                    if rows.count > 1 {
                        HStack(spacing: 12) {
                            ForEach(rows[1]) { shot in
                                ShotTypeButton(shotType: shot, color: playerColor) { handleShotTypeSelect(shot) }
                            }
                        }
                    }
                    cancelButton
                }
                .padding(.horizontal, 24)
            }
        }
    }

    /// A court smaller than this cannot be tapped reliably (9 zones)
    static let minimumCourtHeight: CGFloat = 300

    /// "Wie serveert eerst?" above START GAME 1: the choice of the setup can
    /// still change here, once the racket has been spun
    private var firstServerPicker: some View {
        VStack(spacing: 10) {
            Text("Wie serveert eerst?", bundle: textBundle)
                .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                .foregroundColor(SharedColors.textSecondary)
            HStack(spacing: 10) {
                firstServerButton(Player.player1, SharedColors.accent)
                firstServerButton(Player.player2, SharedColors.steelBlue)
            }
        }
        .padding(.bottom, 14)
    }

    private func firstServerButton(_ player: Player, _ color: Color) -> some View {
        let selected = game.currentServer == player
        let name = match.name(for: player)
        return Button {
            match.changeFirstServer(to: player)
            matchChanged()
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .stroke(color, lineWidth: 2)
                    .frame(width: 18, height: 18)
                    .overlay(Circle().fill(selected ? color : Color.clear).frame(width: 10, height: 10))
                Text(name)
                    .font(SharedFonts.system(14, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .foregroundColor(selected ? color : SharedColors.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(color.opacity(selected ? 0.15 : 0.05))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(selected ? 0.6 : 0.15), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("\(name) serveert eerst"))
    }

    /// START at the first serve of a game: from then the rally clock runs, so
    /// the warm-up and the break between games never count as a rally
    private var startButton: some View {
        Button(action: {
            stepChange {
                game.start()
            }
            matchChanged()
        }) {
            HStack(spacing: 10) {
                AppSymbol("play.fill", size: 16, color: SharedColors.onAccent)
                Text("START GAME \(match.currentGameNumber)")
                    .font(SharedFonts.system(15, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(SharedColors.onAccent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(SharedColors.accent)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start game \(match.currentGameNumber)")
    }

    /// Save (the session's store) and send the new state to live viewers
    private func matchChanged() {
        onMatchChanged(match)
        LiveShareSync.send(matchId: match.id, snapshot: match.liveSnapshot(),
                           photos: { [photo(Player.player1), photo(Player.player2)] })
    }

    /// On every step of a point: back out, or count it without knowing how (same height as before)
    private var cancelButton: some View {
        HStack(spacing: 24) {
            Button(action: {
                game.clearSelection()
                volley = false
            }) {
                Text("Annuleren", bundle: textBundle)
                    .font(SharedFonts.system(13, weight: .medium, design: .rounded))
                    .foregroundColor(SharedColors.textMuted)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            Button(action: { handleUnseenPoint() }) {
                Text("Niet gezien", bundle: textBundle)
                    .font(SharedFonts.system(13, weight: .semibold, design: .rounded))
                    .foregroundColor(playerColor)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Game / match over

    // MARK: - Result card (as on iOS)

    private func photo(_ player: Player) -> Data? {
        PlayerPhotos.photo(in: photos, id: player == Player.player1 ? match.player1Id : match.player2Id, name: match.name(for: player))
    }

    private func computeBadgeEarnings() -> [MatchBadgeEarning] {
        guard match.isMatchOver else { return [] }
        return SharedMatchBadgesStrip.earnings(player1Id: match.player1Id, player1Name: match.player1Name,
                                               player2Id: match.player2Id, player2Name: match.player2Name,
                                               badgeInput: match.badgeInput)
    }

    /// Game over and match over, the same card as iOS' GameOverOverlay
    private var resultCard: some View {
        var secondary: [ResultButton] = [ResultButton(loc("Analyse"), icon: "magnifyingglass") {
            analysedGame = game
            showingAnalysis = true
        }]
        secondary.append(ResultButton(loc("Coachkaart"), icon: "list.bullet.clipboard") { showingCard = true })
        if shareText != nil {
            secondary.append(ResultButton(loc("Deel score"), icon: "square.and.arrow.up") { showingShare = true })
            if Features.shared.playerAccount && match.isMatchOver && !PracticeMatches.shared.contains(match.id) {
                secondary.append(ResultButton(loc("Stuur naar speler"), icon: "person.crop.circle") { showingSendLink = true })
            }
        }
        let primary: ResultButton
        // "Sluiten" next to "Nieuwe wedstrijd": the card covers Stop, so without
        // it the only way home was a new match (competitie-avond, 30 October)
        var outlined: ResultButton? = nil
        if match.isMatchOver {
            if let onNewMatch {
                primary = ResultButton(loc("Nieuwe wedstrijd")) { onNewMatch() }
                outlined = ResultButton(loc("Sluiten")) { onExit() }
            } else {
                primary = ResultButton(loc("Klaar")) { onExit() }
            }
        } else {
            primary = ResultButton(loc("Volgende game")) {
                match.onGameEnd()
                matchChanged()
            }
        }
        return MatchResultOverlay(
            result: MatchResult.coach(match, game: game),
            player1Photo: photo(Player.player1), player2Photo: photo(Player.player2),
            badgeEarnings: badgeEarnings, onBadges: { showingBadges = true },
            secondary: secondary, primary: primary, outlined: outlined,
            onUndo: {
                // Back in play: the match is no longer finished
                match.status = MatchStatus.inProgress
                game.undoLastPoint()
                matchChanged()
            },
            link: match.isMatchOver ? nil : ResultButton(loc("Stop wedstrijd")) { requestStop() }
        )
        .sheet(isPresented: $showingShare) {
            if let shareText {
                SharedMatchShareView(report: match.shareReport, player1Photo: photo(Player.player1), player2Photo: photo(Player.player2),
                                     shareText: shareText) { showingShare = false }
            }
        }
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
    }

    // MARK: - Rally timer, last point, let and stop


    /// The last three points, newest first: a dot in the scorer's colour,
    /// "Gerard · Winner · Volley drop · Voor Links" (Core's Point.summary) and
    /// the score after that point
    private var lastPointsPanel: some View {
        let rows = LastPointRow.rows(of: game, count: 3)
        return VStack(alignment: .leading, spacing: 8) {
            Text("LAATSTE PUNTEN", bundle: textBundle)
                .font(SharedFonts.system(10, weight: .semibold, design: .rounded))
                .tracking(1.8)
                .foregroundColor(SharedColors.textSecondary)
            ForEach(0..<rows.count, id: \.self) { index in
                let row = rows[index]
                HStack(spacing: 10) {
                    Circle()
                        .fill(row.scorer == Player.player1 ? SharedColors.accent : SharedColors.steelBlue)
                        .frame(width: 8, height: 8)
                    Text(row.text)
                        .font(SharedFonts.system(13))
                        .foregroundColor(index == 0 ? SharedColors.textPrimary : SharedColors.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    Text(row.score)
                        .font(SharedFonts.system(13, weight: .semibold, design: .rounded))
                        #if !SKIP
                        .monospacedDigit()
                        #endif
                        .foregroundColor(index == 0 ? SharedColors.textPrimary : SharedColors.textSecondary)
                }
            }
        }
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(SharedColors.line(0.12), lineWidth: 1))
    }

    /// The level of this device, taken once from the height of this screen
    private func measureDevice(height: Double) {
        if deviceLevelKnown || height <= 0.0 { return }
        DeviceProfile.shared.measuredHeight = height
        deviceLevel = DeviceProfile.shared.level(availableHeight: height)
        deviceLevelKnown = true
    }

    /// How the next point is entered: the setting, or Eenvoudig on a device
    /// that offers nothing else (`CoachSupportLevel.minimal`)
    private var entryMode: CoachInputMode {
        DeviceProfile.entryMode(stored: inputSetting, level: deviceLevel, keepsDetailed: keepsDetailed)
    }

    /// Uitgebreid or Eenvoudig for the next point (Gerd-Jan, 7 November 2026:
    /// the setting alone was too hidden). Also changes Instellingen → Coachen.
    /// A minimal device has no choice; a limited one hears why Eenvoudig fits better.
    private var inputSwitch: some View {
        VStack(alignment: .leading, spacing: 6) {
            if deviceLevel == CoachSupportLevel.minimal && !keepsDetailed {
                Text(CoachDeviceText.unavailable)
                    .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                    .foregroundColor(SharedColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 8) {
                    Text("Invoer", bundle: textBundle)
                        .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                        .foregroundColor(SharedColors.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    inputOption(CoachInputMode.detailed)
                    inputOption(CoachInputMode.simple)
                }
                if deviceLevel != CoachSupportLevel.full && entryMode == CoachInputMode.detailed {
                    Text(CoachDeviceText.tightFit)
                        .font(SharedFonts.system(11, weight: .medium, design: .rounded))
                        .foregroundColor(SharedColors.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func inputOption(_ mode: CoachInputMode) -> some View {
        let selected = entryMode == mode
        return Button { inputSetting = mode.rawValue } label: {
            Text(mode.title)
                .font(SharedFonts.system(12, weight: .semibold, design: .rounded))
                .foregroundColor(selected ? SharedColors.accent : SharedColors.textSecondary)
                .lineLimit(1)
                .padding(EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 12))
                .background(selected ? SharedColors.accent.opacity(0.12) : SharedColors.tint(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
    }

    /// "Wie vraagt de let?", as iOS' LetSelectorOverlay: tapping beside it cancels
    private var letOverlay: some View {
        ZStack {
            SharedColors.background.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture { showingLet = false }
            VStack(spacing: 20) {
                Text("LET")
                    .font(SharedFonts.system(22, weight: .bold, design: .rounded))
                    .tracking(3)
                    .foregroundColor(SharedColors.textPrimary)
                Text("Wie vraagt de let?", bundle: textBundle)
                    .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                    .foregroundColor(SharedColors.textSecondary)
                HStack(spacing: 16) {
                    letButton(Player.player1, SharedColors.accent)
                    letButton(Player.player2, SharedColors.steelBlue)
                }
                if game.totalLets > 0 {
                    Text("Lets deze game: \(game.totalLets)", bundle: textBundle)
                        .font(SharedFonts.system(12, weight: .medium, design: .rounded))
                        .foregroundColor(SharedColors.textMuted)
                }
                Button { showingLet = false } label: {
                    Text("Annuleren", bundle: textBundle)
                        .font(SharedFonts.system(14, weight: .semibold, design: .rounded))
                        .foregroundColor(SharedColors.textSecondary)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(SharedColors.tint(0.1))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(24)
            .background(SharedColors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(SharedColors.line(0.15), lineWidth: 1))
            .padding(.horizontal, 40)
        }
    }

    private func letButton(_ player: Player, _ color: Color) -> some View {
        Button { callLet(player) } label: {
            VStack(spacing: 8) {
                AppSymbol("arrow.counterclockwise", size: 24, color: SharedColors.textPrimary)
                Text(match.name(for: player))
                    .font(SharedFonts.system(14, weight: .semibold, design: .rounded))
                    .foregroundColor(SharedColors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(color.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    private func callLet(_ player: Player) {
        game.addLet(requestedBy: player)
        showingLet = false
        matchChanged()
    }

    /// Stop, as on iOS (Core's Match.stopAction): a finished match is saved
    /// and closed, an empty one dropped, anything else asks
    private func requestStop() {
        switch match.stopAction {
        case .finish:
            onExit()
        case .discard:
            stopLive()
            if let onDiscard { onDiscard() } else { onExit() }
        case .ask:
            showingStop = true
        }
    }

    /// The match ends here without a final score: viewers see it is over
    private func stopLive() {
        guard LiveShare.shared.isLive(match.id) else { return }
        Task { await LiveShare.shared.stop() }
    }

    private var stopOverlay: some View {
        overlayCard {
            Text(Match.stopTitle)
                .font(SharedFonts.system(18, weight: .bold, design: .rounded))
                .foregroundColor(SharedColors.textPrimary)
            Text(match.stopMessage)
                .font(SharedFonts.system(13))
                .foregroundColor(SharedColors.textSecondary)
                .multilineTextAlignment(.center)
            overlayButton(loc("Bewaar en ga later verder"), SharedColors.accent) {
                showingStop = false
                onExit()
            }
            if let onAbandon {
                overlayButton(loc("Opslaan als incompleet"), SharedColors.textSecondary) {
                    showingStop = false
                    stopLive()
                    onAbandon()
                }
            }
            overlayButton(loc("Uitslag aanvullen"), SharedColors.textSecondary) {
                showingStop = false
                showingComplete = true
            }
            if let onDiscard {
                overlayButton(loc("Niet opslaan"), SharedColors.error) {
                    showingStop = false
                    stopLive()
                    onDiscard()
                }
            }
            Button(loc("Doorspelen")) { showingStop = false }
                .foregroundColor(SharedColors.textSecondary)
        }
    }

    private func overlayCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            SharedColors.background.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                content()
            }
            .padding(24)
            .background(SharedColors.surface).clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(SharedColors.accent.opacity(0.4), lineWidth: 1))
            .padding(24)
        }
    }

    private func overlayButton(_ title: String, _ color: Color, action: @escaping () -> Void) -> some View {
        ActionButton(title, color: color, action: action)
    }

    // MARK: - Bottom actions

    private var bottomActions: some View {
        HStack(spacing: 8) {
            coachActionButton("LET CALL", icon: "arrow.counterclockwise",
                              disabled: game.selectedPlayer != nil || game.isGameOver || match.isMatchOver) {
                showingLet = true
            }
            coachActionButton("UNDO", icon: "arrow.uturn.backward",
                              disabled: game.selectedZone != nil || !game.canUndo || match.isMatchOver) {
                game.undoLastPoint()
                matchChanged()
            }
        }
    }

    private func coachActionButton(_ title: String, icon: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        ActionButton(title, icon: icon, color: SharedColors.textPrimary, disabled: disabled, action: action)
    }

    // MARK: - Handlers (mirror ContentView.swift's coach handlers)

    /// One step of entering a point. Animated on iOS; on Android at once, since
    /// the animation made the screen jump on a slower phone (Samsung A13, 1 November 2026)
    private func stepChange(_ change: () -> Void) {
        #if SKIP
        change()
        #else
        withAnimation(.easeInOut(duration: 0.2)) { change() }
        #endif
    }

    private func handleScoreTap(_ player: Player) {
        guard !game.isGameOver else { return }
        stepChange {
            if game.selectedPlayer == player {
                game.clearSelection()
            } else {
                game.selectPlayer(player)
                // Eenvoudig: only who and where, so straight on to the court
                if entryMode == CoachInputMode.simple {
                    game.selectPointType(PointType.rally)
                }
            }
        }
    }

    private func selectPointType(_ pointType: PointType) {
        stepChange {
            game.selectPointType(pointType)
        }
        if game.scoringStep == .selectPlayer {
            matchChanged()
        }
    }

    private func handleErrorKind(_ kind: ErrorKind?) {
        stepChange {
            game.selectErrorKind(kind)
        }
        matchChanged()
    }

    private func handleZoneTap(_ zone: CourtZone) {
        guard game.selectedPlayer != nil else { return }
        stepChange {
            game.selectZone(zone)
        }
        if game.scoringStep == .selectPlayer {
            matchChanged()
        }
    }

    private func handleUnseenPoint() {
        stepChange {
            game.addUnseenPoint()
        }
        volley = false
        matchChanged()
    }

    private func handleShotTypeSelect(_ shotType: ShotType) {
        stepChange {
            game.addPoint(shotType: shotType, isVolley: volley)
        }
        volley = false
        matchChanged()
    }
}

/// Time since the last point or let, like iOS' rally timer. A view of its own:
/// only this ticks every second, not the whole scoring screen (T18).
struct RallyClock: View {
    let game: Game
    let hidden: Bool
    @State private var now = Date()

    var body: some View {
        let seconds = Int(game.rallySeconds(at: now))
        let text = (seconds / 60 < 10 ? "0" : "") + "\(seconds / 60):" + (seconds % 60 < 10 ? "0" : "") + "\(seconds % 60)"
        return HStack(spacing: 6) {
            AppSymbol("timer", size: 12, color: SharedColors.textMuted)
            VStack(alignment: .leading, spacing: 1) {
            Text("RALLY")
                .font(SharedFonts.system(8, weight: .medium, design: .rounded))
                .tracking(1)
                .foregroundColor(SharedColors.textMuted)
            Text(text)
                .font(SharedFonts.system(14, weight: .bold, design: .rounded))
                #if !SKIP
                .monospacedDigit()
                #endif
                .foregroundColor(SharedColors.textSecondary)
            }
        }
        .opacity(hidden ? 0.0 : 1.0)
        .accessibilityLabel(loc("Rallytijd \(text)"))
        // Stops ticking while the game is over
        .task(id: hidden) {
            while !Task.isCancelled && !hidden {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                now = Date()
            }
        }
    }
}

/// The point being entered, in one line instead of the full scoreboard: on a
/// short screen (large display zoom) the court and the choices need the room.
/// Tapping the selected player's side cancels, as on the full scoreboard.
struct CompactScoreBar: View {
    let game: Game
    let match: Match
    let onSelectPlayer: (Player) -> Void

    var body: some View {
        HStack(spacing: 8) {
            side(Player.player1)
            Text("\(match.player1GamesWon)–\(match.player2GamesWon)")
                .font(SharedFonts.system(13, weight: .bold, design: .rounded))
                .foregroundColor(SharedColors.textMuted)
                .lineLimit(1)
            side(Player.player2)
        }
        .padding(6)
        .background(SharedColors.tint(0.055))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(SharedColors.line(0.10), lineWidth: 1))
    }

    private func side(_ player: Player) -> some View {
        let color = player == Player.player1 ? SharedColors.accent : SharedColors.steelBlue
        let selected = game.selectedPlayer == player
        let score = player == Player.player1 ? game.player1Score : game.player2Score
        return Button { onSelectPlayer(player) } label: {
            HStack(spacing: 6) {
                if player == Player.player2 { scoreText(score, color: color, selected: selected) }
                Text(game.name(for: player))
                    .font(SharedFonts.system(13, weight: .bold, design: .rounded))
                    .foregroundColor(selected ? color : SharedColors.textSecondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: player == Player.player1 ? .leading : .trailing)
                if player == Player.player1 { scoreText(score, color: color, selected: selected) }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(selected ? color.opacity(0.18) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(selected ? 0.7 : 0.0), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc("Punt voor \(game.name(for: player))"))
    }

    private func scoreText(_ score: Int, color: Color, selected: Bool) -> some View {
        Text("\(score)")
            .font(SharedFonts.system(22, weight: .bold, design: .rounded))
            .foregroundColor(selected ? color : SharedColors.textPrimary)
    }
}

/// Content centred in the space it gets, and scrollable when it is taller
/// (point types or shots with large text on a short screen)
struct FitOrScroll<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView(.vertical) {
                content
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: geometry.size.height)
            }
        }
    }
}

/// One row of the coach screen's "Laatste punten": who scored, how, and the
/// score right after that point
struct LastPointRow {
    let scorer: Player
    let text: String
    let score: String

    /// The newest `count` points, newest first
    static func rows(of game: Game, count: Int) -> [LastPointRow] {
        var all: [LastPointRow] = []
        var p1 = 0
        var p2 = 0
        for point in game.points {
            if point.scorer == Player.player1 { p1 += 1 } else { p2 += 1 }
            all.append(LastPointRow(scorer: point.scorer, text: "\(game.name(for: point.scorer)) · \(point.summary)", score: "\(p1)–\(p2)"))
        }
        var rows: [LastPointRow] = []
        var index = all.count - 1
        while index >= 0 && rows.count < count {
            rows.append(all[index])
            index -= 1
        }
        return rows
    }
}
