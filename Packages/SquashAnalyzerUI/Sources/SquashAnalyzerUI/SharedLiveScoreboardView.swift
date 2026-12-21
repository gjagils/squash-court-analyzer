import SwiftUI
import SquashAnalyzerCore

/// The scoreboard of a followed live match, as a page inside "Wedstrijd
/// volgen": the players, the points large, the games and the game scores; a
/// team match shows the stand in games and its four partijen. Reads the live
/// server every few seconds while it is open (`LiveScoreboard`), so it works
/// with or without the match on the lock screen.
public struct SharedLiveScoreboardView: View {
    private let target: LiveFollowTarget
    /// After "Stoppen met volgen": back to the list
    private let onStopped: () -> Void

    @State private var board: LiveScoreboard
    @State private var busy = false
    @State private var problem: String? = nil

    public init(target: LiveFollowTarget, onStopped: @escaping () -> Void) {
        self.target = target
        self.onStopped = onStopped
        _board = State(initialValue: LiveScoreboard(target: target, transport: LiveFollow.shared.transport))
    }

    private var follow: LiveFollow { LiveFollow.shared }

    public var body: some View {
        ZStack {
            SharedColors.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    statusPill
                    if let snapshot = board.snapshot {
                        single(snapshot)
                    } else if let stand = board.stand {
                        team(stand)
                    } else if board.phase == LiveScoreboardPhase.loading {
                        Text("De stand ophalen…", bundle: textBundle)
                            .font(SharedFonts.system(14))
                            .foregroundColor(SharedColors.textSecondary)
                            .padding(.top, 40)
                    }
                    if let notice {
                        Text(notice)
                            .font(SharedFonts.system(13))
                            .foregroundColor(SharedColors.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // A finished match is not put on the lock screen any more; one that is there can still be taken off
                    if follow.presenter != nil && !board.isOver && (!board.isFinished || follow.isFollowing(target)) {
                        lockScreen
                    }
                }
                .padding(20)
            }
        }
        .pageTitle(target.isTeam ? loc("Teamwedstrijd") : loc("Live wedstrijd"))
        // The screen stays on while a match that is going is on it; not for a
        // final stand, and never after leaving (coach and referee screens set
        // it themselves and cannot be under this page)
        .task {
            ScreenAwake.set(true)
            await board.run()
            ScreenAwake.set(false)
        }
        .onChange(of: board.isFinished) { _, finished in
            ScreenAwake.set(!finished && !board.isOver)
        }
        .onDisappear { ScreenAwake.set(false) }
        .preferredColorScheme(SharedColors.preferredScheme)
    }

    // MARK: - Status

    /// LIVE while the server's stand is on screen and the match is going
    @ViewBuilder
    private var statusPill: some View {
        if board.hasStand {
            if board.phase == LiveScoreboardPhase.live && !board.isFinished {
                LivePill(text: "LIVE")
            } else if board.isFinished || board.phase == LiveScoreboardPhase.ended {
                quietPill(loc("AFGELOPEN"))
            } else {
                quietPill(loc("GEEN VERBINDING"))
            }
        }
    }

    private func quietPill(_ text: String) -> some View {
        Text(text)
            .font(SharedFonts.system(11, weight: .bold, design: .rounded))
            .tracking(1)
            .foregroundColor(SharedColors.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .overlay(Capsule().stroke(SharedColors.line(0.25), lineWidth: 1))
    }

    /// What is wrong with the stand on screen, if anything
    private var notice: String? {
        if board.phase == LiveScoreboardPhase.notFound { return LiveFollowError.notFound.message }
        if board.phase == LiveScoreboardPhase.ended && !board.isFinished {
            return loc("Live delen is gestopt. Dit is de laatst bekende stand.")
        }
        if board.phase == LiveScoreboardPhase.lost {
            return board.hasStand
                ? loc("Geen verbinding met de live-server. Dit is de laatst bekende stand.")
                : LiveFollowError.noConnection.message
        }
        return nil
    }

    // MARK: - A single match

    private func playerColor(_ player: Int) -> Color {
        player == 1 ? SharedColors.accent : SharedColors.steelBlueLight
    }

    private func single(_ snapshot: LiveSnapshot) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                side(snapshot, 1)
                side(snapshot, 2)
            }
            bigScore(snapshot.points(1), snapshot.points(2))
                .readAsOne("\(snapshot.p1) \(snapshot.points(1)), \(snapshot.p2) \(snapshot.points(2))")
            HStack(spacing: 8) {
                gamesBox(snapshot.won(1), player: 1)
                Text("games", bundle: textBundle)
                    .font(SharedFonts.system(13, weight: .semibold, design: .rounded))
                    .foregroundColor(SharedColors.textSecondary)
                gamesBox(snapshot.won(2), player: 2)
            }
            Text(statusLine(snapshot))
                .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                .foregroundColor(snapshot.gameBallPlayer != nil ? SharedColors.accent : SharedColors.textSecondary)
                .multilineTextAlignment(.center)
            if !snapshot.scoreboardGames.isEmpty {
                gamesCard(snapshot)
            }
            if let lastPoint = snapshot.lastPoint, !lastPoint.isEmpty, !snapshot.isFinished {
                HStack(spacing: 6) {
                    Text("Laatste punt", bundle: textBundle)
                        .foregroundColor(SharedColors.textSecondary)
                    Text(lastPoint)
                        .foregroundColor(SharedColors.textPrimary)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                .font(SharedFonts.system(13))
            }
        }
    }

    private func side(_ snapshot: LiveSnapshot, _ player: Int) -> some View {
        let color = playerColor(player)
        let won = snapshot.isFinished && snapshot.winner == player
        return VStack(spacing: 6) {
            ZStack(alignment: .bottomTrailing) {
                PlayerPhotoView(photo: board.photo(player), name: snapshot.name(player), size: 56, color: color)
                    .overlay(Circle().stroke(color, lineWidth: 2.5))
                Circle()
                    .fill(SharedColors.serverIndicator)
                    .frame(width: 13, height: 13)
                    .overlay(Circle().stroke(SharedColors.background, lineWidth: 2))
                    .opacity(snapshot.isServing(player) ? 1.0 : 0.0)
            }
            Text(snapshot.name(player))
                .font(SharedFonts.system(17, weight: .bold, design: .rounded))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(won ? loc("Winnaar") : " ")
                .font(SharedFonts.system(12, weight: .semibold, design: .rounded))
                .foregroundColor(SharedColors.gold)
        }
        .frame(maxWidth: .infinity)
        .readAsOne(snapshot.name(player) + (won ? ", " + loc("Winnaar") : ""))
    }

    private func bigScore(_ left: Int, _ right: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(String(left))
            Text("–")
                .font(SharedFonts.system(44, weight: .bold, design: .rounded))
                .foregroundColor(SharedColors.textSecondary)
            Text(String(right))
        }
        .font(SharedFonts.system(88, weight: .heavy, design: .rounded))
        .foregroundColor(SharedColors.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }

    private func gamesBox(_ games: Int, player: Int) -> some View {
        let color = playerColor(player)
        return Text(String(games))
            .font(SharedFonts.system(16, weight: .bold, design: .rounded))
            .foregroundColor(color)
            .frame(minWidth: 28, minHeight: 28)
            .background(color.opacity(0.18))
            .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    /// "Game 4 · Sanne serveert rechts", "Pauze", "Inspelen", "Sanne wint 3-1"
    private func statusLine(_ snapshot: LiveSnapshot) -> String {
        if snapshot.isFinished {
            let high = String(max(snapshot.won(1), snapshot.won(2)))
            let low = String(min(snapshot.won(1), snapshot.won(2)))
            if let winner = snapshot.winner, winner == 1 || winner == 2 {
                return loc("\(snapshot.name(winner)) wint \(high)-\(low)")
            }
            return loc("Afgelopen")
        }
        if snapshot.isBetween { return loc("Pauze na game \(String(snapshot.gameNumber))") }
        var parts: [String] = []
        if snapshot.isWarmup {
            parts.append(loc("Inspelen"))
        } else {
            parts.append(loc("Game \(String(snapshot.gameNumber)) · best of \(String(snapshot.bestOf))"))
        }
        if snapshot.gameBallPlayer != nil {
            parts.append(snapshot.isMatchBall ? loc("Matchbal") : loc("Gamebal"))
        } else if snapshot.server == 1 || snapshot.server == 2 {
            let name = snapshot.name(snapshot.server)
            parts.append(snapshot.side == "L" ? loc("\(name) serveert links") : loc("\(name) serveert rechts"))
        }
        return parts.joined(separator: " · ")
    }

    private func gamesCard(_ snapshot: LiveSnapshot) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Games", bundle: textBundle)
                    .foregroundColor(SharedColors.textSecondary)
                Spacer(minLength: 8)
                Text(snapshot.p1)
                    .foregroundColor(playerColor(1))
                    .lineLimit(1)
                    .frame(width: 72)
                Text(snapshot.p2)
                    .foregroundColor(playerColor(2))
                    .lineLimit(1)
                    .frame(width: 72)
            }
            .font(SharedFonts.system(12, weight: .semibold, design: .rounded))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            ForEach(snapshot.scoreboardGames) { game in
                Rectangle().fill(SharedColors.line(0.13)).frame(height: 1)
                HStack(spacing: 0) {
                    Text(game.current ? loc("Game \(String(game.id)) · nu") : loc("Game \(String(game.id))"))
                        .foregroundColor(game.current ? SharedColors.support : SharedColors.textSecondary)
                    Spacer(minLength: 8)
                    gameScore(game.p1, strong: game.current || game.winner == 1)
                    gameScore(game.p2, strong: game.current || game.winner == 2)
                }
                .font(SharedFonts.system(15, design: .rounded))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(game.current ? SharedColors.support.opacity(0.08) : Color.clear)
                .readAsOne(loc("Game \(String(game.id))") + ": \(game.p1)-\(game.p2)")
            }
        }
        .background(SharedColors.brandCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(SharedColors.brandCardStroke, lineWidth: 1))
    }

    private func gameScore(_ points: Int, strong: Bool) -> some View {
        Text(String(points))
            .font(SharedFonts.system(15, weight: strong ? .bold : .regular, design: .rounded))
            .foregroundColor(strong ? SharedColors.textPrimary : SharedColors.textSecondary)
            .frame(width: 72)
    }

    // MARK: - A team match

    private func team(_ stand: TeamFollowStand) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                teamName(stand.home, player: 1)
                teamName(stand.away, player: 2)
            }
            bigScore(stand.homeGames, stand.awayGames)
                .readAsOne("\(stand.home) \(stand.homeGames), \(stand.away) \(stand.awayGames)")
            Text(loc("games · \(String(stand.decidedCount)) van 4 partijen gespeeld"))
                .font(SharedFonts.system(14, weight: .medium, design: .rounded))
                .foregroundColor(SharedColors.textSecondary)
            VStack(spacing: 0) {
                ForEach(slots(stand)) { item in
                    if item.id > 1 {
                        Rectangle().fill(SharedColors.line(0.13)).frame(height: 1)
                    }
                    partijRow(stand, item)
                }
            }
            .background(SharedColors.brandCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(SharedColors.brandCardStroke, lineWidth: 1))
        }
    }

    private func teamName(_ name: String, player: Int) -> some View {
        Text(name)
            .font(SharedFonts.system(17, weight: .bold, design: .rounded))
            .foregroundColor(playerColor(player))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
    }

    /// E1–E4, with or without a partij on the server
    private func slots(_ stand: TeamFollowStand) -> [ScoreboardSlot] {
        var list: [ScoreboardSlot] = []
        for slot in 1...4 {
            list.append(ScoreboardSlot(id: slot, partij: stand.partij(slot)))
        }
        return list
    }

    private func partijRow(_ stand: TeamFollowStand, _ item: ScoreboardSlot) -> some View {
        let partij = item.partij
        let live = partij?.isLive ?? false
        let winner = partij?.winnerSide ?? 0
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text("E" + String(item.id))
                    .font(SharedFonts.system(13, weight: .semibold, design: .rounded))
                    .foregroundColor(SharedColors.textSecondary)
                    .frame(width: 26, alignment: .leading)
                if let partij {
                    Text(stand.name(partij, side: 1))
                        .font(SharedFonts.system(15, weight: winner == 1 ? .bold : .regular, design: .rounded))
                        .foregroundColor(winner == 1 ? playerColor(1) : (winner == 2 ? SharedColors.textSecondary : SharedColors.textPrimary))
                        .lineLimit(1)
                    Text("–")
                        .font(SharedFonts.system(15, design: .rounded))
                        .foregroundColor(SharedColors.textSecondary)
                    Text(stand.name(partij, side: 2))
                        .font(SharedFonts.system(15, weight: winner == 2 ? .bold : .regular, design: .rounded))
                        .foregroundColor(winner == 2 ? playerColor(2) : (winner == 1 ? SharedColors.textSecondary : SharedColors.textPrimary))
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if partij.gamesWon.count == 2 && (live || partij.isDecided) {
                        Text(String(partij.gamesWon[0]) + "–" + String(partij.gamesWon[1]))
                            .font(SharedFonts.system(15, weight: .bold, design: .rounded))
                            .foregroundColor(SharedColors.textPrimary)
                    }
                } else {
                    Spacer(minLength: 6)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(partijStatus(partij))
                    .font(SharedFonts.system(12, design: .rounded))
                    .foregroundColor(live ? SharedColors.support : SharedColors.textSecondary)
                    .padding(.leading, 32)
                Spacer(minLength: 6)
                if let partij, live, partij.status == "playing", partij.score.count == 2 {
                    Text(String(partij.score[0]) + "–" + String(partij.score[1]))
                        .font(SharedFonts.system(24, weight: .heavy, design: .rounded))
                        .foregroundColor(SharedColors.textPrimary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(live ? SharedColors.support.opacity(0.08) : Color.clear)
    }

    private func partijStatus(_ partij: TeamFollowPartij?) -> String {
        guard let partij else { return loc("Nog niet begonnen") }
        if partij.end == "walkover" { return loc("Niet gespeeld") }
        if partij.end == "retired" { return loc("Opgegeven") }
        if partij.isDecided { return loc("Gespeeld") }
        if partij.status == "playing" {
            let game = partij.gamesWon.count == 2 ? partij.gamesWon[0] + partij.gamesWon[1] + 1 : 1
            return loc("Nu bezig · game \(String(game))")
        }
        if partij.status == "between" { return loc("Nu bezig · pauze") }
        if partij.status == "warmup" { return loc("Inspelen") }
        return loc("Nog niet begonnen")
    }

    // MARK: - Lock screen

    private var lockScreen: some View {
        VStack(spacing: 12) {
            Toggle(isOn: Binding(get: { follow.isFollowing(target) }, set: { on in
                Task { await setFollowing(on) }
            })) {
                Text("Op vergrendelscherm", bundle: textBundle)
                    .font(SharedFonts.system(15, weight: .semibold))
                    .foregroundColor(SharedColors.textPrimary)
            }
            .tint(SharedColors.accent)
            .disabled(busy)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(SharedColors.tint(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            if let problem {
                Text(problem)
                    .font(SharedFonts.system(12))
                    .foregroundColor(SharedColors.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if follow.isFollowing(target) {
                ActionButton(loc("Stoppen met volgen"), style: .text, disabled: busy) {
                    Task {
                        await setFollowing(false)
                        onStopped()
                    }
                }
            }
        }
        .padding(.top, 8)
    }

    private func setFollowing(_ on: Bool) async {
        busy = true
        problem = nil
        if on {
            do {
                try await follow.follow(target)
            } catch {
                problem = (error as? LiveFollowError)?.message ?? LiveFollowError.noConnection.message
            }
        } else {
            await follow.unfollow(target)
        }
        busy = false
    }
}

/// One of E1–E4 on the team scoreboard (no `indices` in a `ForEach`: Skip)
struct ScoreboardSlot: Identifiable {
    let id: Int
    let partij: TeamFollowPartij?
}
