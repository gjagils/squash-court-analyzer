import Foundation
import Observation

// The scoreboard in the app (Wedstrijd volgen): the stand of a followed live
// match on a full screen. The app reads the same state the viewer page shows
// (GET /api/live/:id, a team match /api/team/:id) every few seconds while the
// screen is open; no push token and no lock screen are needed for it.

/// Where the scoreboard stands with the live server
public enum LiveScoreboardPhase: String, Sendable {
    /// Nothing read yet
    case loading
    /// The stand on screen is the server's latest
    case live
    /// The last read failed; the stand on screen (if any) is the last one known
    case lost
    /// The session is gone (Live stoppen, or idle); the stand on screen is the last one known
    case ended
    /// The first read found no session: the match is over or the link is wrong
    case notFound
}

/// One game in the list under the score
public struct LiveScoreboardGame: Identifiable, Equatable, Sendable {
    /// The game's number, from 1
    public let id: Int
    public let p1: Int
    public let p2: Int
    /// The game under way
    public let current: Bool

    public init(id: Int, p1: Int, p2: Int, current: Bool) {
        self.id = id
        self.p1 = p1
        self.p2 = p2
        self.current = current
    }

    /// 1 or 2 for a finished game, 0 for the game under way or a tie
    public var winner: Int {
        if current || p1 == p2 { return 0 }
        return p1 > p2 ? 1 : 2
    }
}

public extension LiveSnapshot {
    var isFinished: Bool { status == LiveStatus.finished }
    var isBetween: Bool { status == LiveStatus.between }
    var isWarmup: Bool { status == LiveStatus.warmup }
    var isPlaying: Bool { status == LiveStatus.playing }

    /// 1 → player 1's value, 2 → player 2's; 0 when the list is too short
    func value(_ list: [Int], _ player: Int) -> Int {
        let index = player - 1
        return index >= 0 && index < list.count ? list[index] : 0
    }

    func name(_ player: Int) -> String { player == 1 ? p1 : p2 }

    /// The rally score (at the end the score of the last game)
    func points(_ player: Int) -> Int { value(score, player) }

    /// Games won, head start included
    func won(_ player: Int) -> Int { value(gamesWon, player) }

    /// Games needed to win the match: 3 in a best of 5
    var gamesToWin: Int { max(1, bestOf / 2 + 1) }

    /// The game the status line names: the one under way, or the one just
    /// finished during the break and at the end (the same as the lock screen)
    var gameNumber: Int {
        let played = won(1) + won(2)
        if isBetween || isFinished { return max(1, played) }
        return played + 1
    }

    /// The server dot shows only while rallies are played
    func isServing(_ player: Int) -> Bool {
        (isPlaying || isWarmup) && server == player
    }

    /// The player who wins the game with the next rally (PAR-11, win by 2)
    var gameBallPlayer: Int? {
        guard isPlaying else { return nil }
        var player = 1
        while player <= 2 {
            let own = points(player)
            let other = points(3 - player)
            if own + 1 >= 11 && own + 1 - other >= 2 { return player }
            player += 1
        }
        return nil
    }

    /// Game ball that would also win the match
    var isMatchBall: Bool {
        guard let player = gameBallPlayer else { return false }
        return won(player) + 1 == gamesToWin
    }

    /// The finished games, and the game under way as the last row while
    /// rallies are played. Numbered in play order from 1; games without a
    /// score (a head start) are not in `games` and get no row.
    var scoreboardGames: [LiveScoreboardGame] {
        var rows: [LiveScoreboardGame] = []
        var number = 1
        for game in games where game.count == 2 {
            rows.append(LiveScoreboardGame(id: number, p1: game[0], p2: game[1], current: false))
            number += 1
        }
        if isPlaying {
            rows.append(LiveScoreboardGame(id: number, p1: points(1), p2: points(2), current: true))
        }
        return rows
    }
}

/// The stand of one followed match for the scoreboard screen. Reads the live
/// server while `run()` is going (the screen's task) and keeps the last stand
/// when a read fails.
@MainActor
@Observable
public final class LiveScoreboard {
    /// Seconds between two reads while the match is going
    public static let interval: Double = 2.0
    /// The same once the match is finished (a corrected last rally still shows)
    public static let finishedInterval: Double = 15.0
    /// The longest wait after reads that failed
    public static let longestRetry: Double = 30.0

    public let target: LiveFollowTarget
    public var transport: (any LiveTransport)?
    public private(set) var phase: LiveScoreboardPhase = LiveScoreboardPhase.loading
    /// A single match
    public private(set) var snapshot: LiveSnapshot? = nil
    /// A team match (`target.isTeam`)
    public private(set) var stand: TeamFollowStand? = nil
    /// Reads that failed in a row
    public private(set) var failures: Int = 0

    public init(target: LiveFollowTarget, transport: (any LiveTransport)? = nil) {
        self.target = target
        self.transport = transport
    }

    /// A stand to show, live or the last one known
    public var hasStand: Bool { snapshot != nil || stand != nil }

    /// The match is decided (a team match: all four partijen)
    public var isFinished: Bool {
        if let snapshot { return snapshot.isFinished }
        if let stand { return stand.isFinished }
        return false
    }

    /// Nothing more will come: the session is gone
    public var isOver: Bool {
        phase == LiveScoreboardPhase.ended || phase == LiveScoreboardPhase.notFound
    }

    /// "Jan – Piet" or "All Inn 8 – Delft 8", once a stand was read
    public var title: String? {
        if let snapshot { return snapshot.p1 + " – " + snapshot.p2 }
        if let stand { return stand.home + " – " + stand.away }
        return nil
    }

    /// Seconds until the next read: 2 while the match is going, 15 once it is
    /// finished, and 4, 8, 16, 30 after reads that failed in a row
    public var nextDelay: Double {
        if failures > 0 {
            var delay = LiveScoreboard.interval
            var step = 0
            while step < failures && delay < LiveScoreboard.longestRetry {
                delay = delay * 2.0
                step += 1
            }
            return min(delay, LiveScoreboard.longestRetry)
        }
        return isFinished ? LiveScoreboard.finishedInterval : LiveScoreboard.interval
    }

    /// One read of the live server
    public func refresh() async {
        await read()
        if phase == LiveScoreboardPhase.lost { failures += 1 } else { failures = 0 }
    }

    private func read() async {
        guard let transport, let url = URL(string: target.server + target.apiPath) else {
            phase = LiveScoreboardPhase.lost
            return
        }
        let response: AITransportResponse
        do {
            response = try await transport.send(method: "GET", url: url, headers: [:], body: nil)
        } catch {
            phase = LiveScoreboardPhase.lost
            return
        }
        if response.status == 404 {
            phase = hasStand ? LiveScoreboardPhase.ended : LiveScoreboardPhase.notFound
            return
        }
        guard response.status == 200 else {
            phase = LiveScoreboardPhase.lost
            return
        }
        if target.isTeam {
            guard let state = try? JSONDecoder().decode(TeamLiveState.self, from: response.body) else {
                phase = LiveScoreboardPhase.lost
                return
            }
            let read = TeamFollowStand(state: state)
            if stand != read { stand = read }
        } else {
            guard let state = try? JSONDecoder().decode(LiveFollowState.self, from: response.body) else {
                phase = LiveScoreboardPhase.lost
                return
            }
            if snapshot != state.snapshot { snapshot = state.snapshot }
        }
        phase = LiveScoreboardPhase.live
    }

    /// Reads until the task is cancelled (the screen closed) or the session is gone
    public func run() async {
        while !Task.isCancelled {
            await refresh()
            if isOver { return }
            try? await Task.sleep(nanoseconds: UInt64(nextDelay * 1_000_000_000.0))
        }
    }
}
