import Foundation

// MARK: - Competitie: een SBN-teamwedstrijd van vier partijen
//
// An SBN team match is four singles (E1–E4, best of five to 11). The result
// is the games won over the four partijen; competition points are those
// games plus 3 bonus points for the winner. The winner follows the SBN
// Algemeen competitiereglement, art. 23 (decision Gerd-Jan, 6 October 2026):
// most partijen won; equal → the team with a full line-up; both full → most
// games; equal → most rally points; equal → the team that won E1. A win by a
// team that is not full gets no bonus points (23.8). A player who does not
// show up loses the partij as three times 11-0 (reglement regulier, bijlage 1,
// "incompleet team"); a player who gives up loses the rest of the partij:
// all remaining points go to the opponent (Gerd-Jan, 6 October 2026; the
// reglement is silent on it). Everything here is pure and shared with Android; the
// screens live in SquashAnalyzerUI, the file store (TeamMatchStore.swift) is used by both
// platforms.

/// Home or away: which side of a team match
public enum TeamSide: String, Codable, CaseIterable, Sendable {
    case home, away

    public var other: TeamSide { self == .home ? .away : .home }
}

/// One game of a partij, seen from our player. The points may be unknown
/// (a partij filled in from memory, or a game before "Later instappen");
/// who won is always known. A separate shape on purpose, not merged with the other game types: see docs/bewuste-keuzes.md.
public struct TeamGame: Codable, Equatable, Sendable {
    public var ownPoints: Int?
    public var theirPoints: Int?
    public var ownWon: Bool

    public init(ownPoints: Int?, theirPoints: Int?, ownWon: Bool) {
        self.ownPoints = ownPoints
        self.theirPoints = theirPoints
        self.ownWon = ownWon
    }

    /// A game with its score; the winner follows from the points
    public init(own: Int, their: Int) {
        self.ownPoints = own
        self.theirPoints = their
        self.ownWon = own > their
    }

    public var hasPoints: Bool { ownPoints != nil && theirPoints != nil }

    /// "11-8", or "–" when only the winner is known
    public var text: String {
        guard let own = ownPoints, let their = theirPoints else { return "–" }
        return "\(own)-\(their)"
    }

    /// A squash game: to 11, two clear, so 11-9, 12-10, 15-13 but not 11-10
    public static func isValidScore(_ a: Int, _ b: Int) -> Bool {
        let high = max(a, b)
        let low = min(a, b)
        if high < 11 || low < 0 { return false }
        if high == 11 { return low <= 9 }
        return high - low == 2
    }
}

/// How a partij ended when it was not played out: a player gave up in the
/// middle of it, or did not show up at all
public enum TeamPartijEnd: String, Codable, Sendable {
    case retired, walkover
}

/// One of the four partijen (E1–E4) of a team match
public struct TeamPartij: Codable, Equatable, Sendable {
    /// 1...4: E1 is the strongest player of each team
    public var slot: Int
    public var ownPlayer: String
    public var opponentPlayer: String
    public var games: [TeamGame]
    /// The order played on the evening (1...4), when known
    public var playOrder: Int?
    /// A coach or referee match on this phone the games came from
    /// (`MatchHistorySummary.id` and `.kind`)
    public var linkedMatchId: String?
    public var linkedKind: String?
    public var bestOf: Int
    /// Taken over from the live page (another phone's partij); a local edit makes it ours
    public var fromLive: Bool?
    /// Filled in from the SBN team-match page (the back-up for a live page that is gone)
    public var fromSBN: Bool?
    /// A coach or referee match started for this partij that is not finished
    /// yet (its id), and whether our player is its Speler 1: resuming that
    /// match picks the coupling up again. Cleared when the result is linked.
    public var trackingMatchId: String?
    public var trackingOwnIsPlayer1: Bool?
    /// The names came with that match (the partij had none): they go again
    /// when the match is thrown away without a game
    public var trackingFilledNames: Bool?
    /// Whether our player was Speler 1 of the linked match, as chosen when it
    /// was linked: "Vernieuwen" must not guess it again from a name that can
    /// be edited in the meantime
    public var linkedOwnIsPlayer1: Bool?
    /// Set by `giveUp` and `walkover`, which write the remaining games into
    /// `games` (so every count, report and live page works on them as on
    /// played games); only the report and the team rules look at the mark
    public var endedBy: TeamPartijEnd?
    /// How many games were there before the ending added its own, so it can be undone
    public var endedAfter: Int?
    /// The game under way on another phone, as the live page has it (with
    /// `fromLive`): a teammate sees the partij the moment it starts, not only
    /// after its first finished game (Gerd-Jan, 21 November 2026). Never part
    /// of `games`, so no count, report or stand looks at it.
    public var liveOwnPoints: Int?
    public var liveTheirPoints: Int?

    public init(slot: Int, ownPlayer: String = "", opponentPlayer: String = "", games: [TeamGame] = [],
                playOrder: Int? = nil, linkedMatchId: String? = nil, linkedKind: String? = nil, bestOf: Int = 5) {
        self.slot = slot
        self.ownPlayer = ownPlayer
        self.opponentPlayer = opponentPlayer
        self.games = games
        self.playOrder = playOrder
        self.linkedMatchId = linkedMatchId
        self.linkedKind = linkedKind
        self.bestOf = bestOf
    }

    public var label: String { "E\(slot)" }
    public var gamesToWin: Int { MatchStand.gamesToWin(bestOf: bestOf) }

    public var ownGames: Int {
        var count = 0
        for game in games where game.ownWon { count += 1 }
        return count
    }

    public var theirGames: Int { games.count - ownGames }

    /// Rally points of the games whose score is known
    public var ownPoints: Int {
        var total = 0
        for game in games { total += game.ownPoints ?? 0 }
        return total
    }

    public var theirPoints: Int {
        var total = 0
        for game in games { total += game.theirPoints ?? 0 }
        return total
    }

    /// Every game has its score, so the rally points can break a tie
    public var hasAllPoints: Bool {
        for game in games where !game.hasPoints { return false }
        return true
    }

    public var hasEntry: Bool { !games.isEmpty }
    /// Being played on another phone right now
    public var isRunning: Bool { fromLive == true && liveOwnPoints != nil && liveTheirPoints != nil && !isOver }
    /// "7-5": the game under way, ours first; empty when none is
    public var runningText: String {
        guard isRunning, let own = liveOwnPoints, let their = liveTheirPoints else { return "" }
        return "\(own)-\(their)"
    }
    public var isLinked: Bool { linkedMatchId != nil }
    public var isOver: Bool { ownGames >= gamesToWin || theirGames >= gamesToWin }

    /// Decided: did our player win? Nil while the partij is not over
    public var ownWon: Bool? {
        guard isOver else { return nil }
        return ownGames > theirGames
    }

    /// A decided partij takes no more games; neither does a full one
    public var canAddGame: Bool { !isOver && games.count < bestOf }

    /// "3-1" in games
    public var standText: String { "\(ownGames)-\(theirGames)" }

    /// "11-8, 9-11, 11-6, 11-9"
    public var gamesText: String {
        var parts: [String] = []
        for game in games { parts.append(game.text) }
        return parts.joined(separator: ", ")
    }

    /// A game is only accepted while the partij is open; a scored game must
    /// be a real squash score
    public mutating func addGame(_ game: TeamGame) -> Bool {
        guard canAddGame else { return false }
        if let own = game.ownPoints, let their = game.theirPoints, !TeamGame.isValidScore(own, their) { return false }
        games.append(game)
        return true
    }

    public mutating func removeLastGame() {
        if !games.isEmpty { games.removeLast() }
        // The ending wrote games itself; once one is taken away it no longer holds
        endedBy = nil
        endedAfter = nil
    }

    /// One 11-0 game for the winner of an ending
    private func shutout(ownWins: Bool) -> TeamGame {
        TeamGame(ownPoints: ownWins ? 11 : 0, theirPoints: ownWins ? 0 : 11, ownWon: ownWins)
    }

    /// A player gives up (injury): every remaining point goes to the opponent.
    /// The game in progress (its score when they stopped, if known) is won by
    /// the opponent, who gets at least 11 and two clear; the games still
    /// needed are 11-0. Only while the partij is open.
    public mutating func giveUp(ownGivesUp: Bool, currentOwn: Int? = nil, currentTheir: Int? = nil) -> Bool {
        guard !isOver, endedBy == nil else { return false }
        if (currentOwn == nil) != (currentTheir == nil) { return false }
        if let own = currentOwn, let their = currentTheir, own < 0 || their < 0 || own > 99 || their > 99 { return false }
        let winnerIsOwn = !ownGivesUp
        let before = games.count
        var won = winnerIsOwn ? ownGames : theirGames
        if let own = currentOwn, let their = currentTheir {
            let loserPoints = winnerIsOwn ? their : own
            let winnerPoints = max(11, loserPoints + 2)
            games.append(TeamGame(own: winnerIsOwn ? winnerPoints : loserPoints,
                                  their: winnerIsOwn ? loserPoints : winnerPoints))
            won += 1
        }
        while won < gamesToWin {
            games.append(shutout(ownWins: winnerIsOwn))
            won += 1
        }
        endedBy = TeamPartijEnd.retired
        endedAfter = before
        return true
    }

    /// A player did not show up: the other wins three times 11-0. Only for a
    /// partij without games.
    public mutating func walkover(ownWins: Bool) -> Bool {
        guard games.isEmpty, endedBy == nil else { return false }
        for _ in 0..<gamesToWin { games.append(shutout(ownWins: ownWins)) }
        endedBy = TeamPartijEnd.walkover
        endedAfter = 0
        return true
    }

    /// Takes the ending back: the games it wrote go, the played ones stay
    /// (all of them, for a mark that came in without a count)
    public mutating func clearEnd() {
        guard endedBy != nil else { return }
        if let after = endedAfter {
            while games.count > after { games.removeLast() }
        }
        endedBy = nil
        endedAfter = nil
    }

    /// Our player did not show up (so our team is not full)
    public var ownMissing: Bool { endedBy == TeamPartijEnd.walkover && ownWon == false }
    /// Their player did not show up
    public var theirMissing: Bool { endedBy == TeamPartijEnd.walkover && ownWon == true }

    /// "opgave" or "niet verschenen" for a partij that was not played out
    public var endText: String? {
        guard let end = endedBy else { return nil }
        return end == TeamPartijEnd.retired ? L10n.text("opgave") : L10n.text("niet verschenen")
    }

    /// The games of a match seen from our player, in play order: the head
    /// start ("Later instappen"), the tracked games, then the games filled in
    /// afterwards. Untracked games have no score, only who won them; within
    /// the head start and within the filled-in games player 1's come first.
    static func gamesSeenFromOwn(player1Before: Int, player2Before: Int, tracked: [HistoryGameScore],
                                 player1After: Int, player2After: Int, ownIsPlayer1: Bool) -> [TeamGame] {
        var result: [TeamGame] = []
        for _ in 0..<max(0, player1Before) { result.append(TeamGame(ownPoints: nil, theirPoints: nil, ownWon: ownIsPlayer1)) }
        for _ in 0..<max(0, player2Before) { result.append(TeamGame(ownPoints: nil, theirPoints: nil, ownWon: !ownIsPlayer1)) }
        for game in tracked {
            let player1Won = game.winner == Player.player1.rawValue
            let own = ownIsPlayer1 ? game.player1Score : game.player2Score
            let their = ownIsPlayer1 ? game.player2Score : game.player1Score
            result.append(TeamGame(ownPoints: own, theirPoints: their, ownWon: player1Won == ownIsPlayer1))
        }
        for _ in 0..<max(0, player1After) { result.append(TeamGame(ownPoints: nil, theirPoints: nil, ownWon: ownIsPlayer1)) }
        for _ in 0..<max(0, player2After) { result.append(TeamGame(ownPoints: nil, theirPoints: nil, ownWon: !ownIsPlayer1)) }
        return result
    }

    /// The games of a tracked coach or referee match, seen from our player.
    /// The summary says how many untracked games came before scoring started
    /// and how many of those player 1 won; without that (an older caller)
    /// player 1's untracked games are taken to come first.
    public static func linkedGames(from summary: MatchHistorySummary, ownIsPlayer1: Bool) -> [TeamGame] {
        var trackedPlayer1 = 0
        var trackedPlayer2 = 0
        for game in summary.games {
            if game.winner == Player.player1.rawValue { trackedPlayer1 += 1 } else { trackedPlayer2 += 1 }
        }
        let untrackedPlayer1 = max(0, summary.player1Games - trackedPlayer1)
        let untrackedPlayer2 = max(0, summary.player2Games - trackedPlayer2)
        let before = max(0, min(summary.untrackedBefore, untrackedPlayer1 + untrackedPlayer2))
        let player1Before = min(untrackedPlayer1, min(before, max(0, summary.player1GamesBefore ?? before)))
        let player2Before = min(untrackedPlayer2, before - player1Before)
        return gamesSeenFromOwn(player1Before: player1Before, player2Before: player2Before, tracked: summary.games,
                                player1After: untrackedPlayer1 - player1Before, player2After: untrackedPlayer2 - player2Before,
                                ownIsPlayer1: ownIsPlayer1)
    }

    /// Names, games and link of a tracked match; the partij is no longer in
    /// progress and no longer ended by hand
    private mutating func applyLink(id: String, kind: String, player1Name: String, player2Name: String,
                                    games: [TeamGame], bestOf: Int, ownIsPlayer1: Bool) {
        ownPlayer = ownIsPlayer1 ? player1Name : player2Name
        opponentPlayer = ownIsPlayer1 ? player2Name : player1Name
        self.games = games
        linkedMatchId = id
        linkedKind = kind
        linkedOwnIsPlayer1 = ownIsPlayer1
        trackingMatchId = nil
        trackingOwnIsPlayer1 = nil
        trackingFilledNames = nil
        endedBy = nil
        endedAfter = nil
        self.bestOf = bestOf
    }

    /// Takes the names and games of a tracked match; "Vernieuwen" does the same again
    public mutating func link(_ summary: MatchHistorySummary, ownIsPlayer1: Bool) {
        applyLink(id: summary.id, kind: summary.kind, player1Name: summary.player1Name, player2Name: summary.player2Name,
                  games: TeamPartij.linkedGames(from: summary, ownIsPlayer1: ownIsPlayer1), bestOf: summary.bestOf,
                  ownIsPlayer1: ownIsPlayer1)
    }

    /// Reads the linked match again (e.g. after its result was completed),
    /// from the same player's side as when it was linked. Without a stored
    /// side (a link from before) the name is compared, ignoring case and spaces.
    public mutating func refreshLink(from summary: MatchHistorySummary) {
        var ownFirst = linkedOwnIsPlayer1
        if ownFirst == nil {
            let own = ownPlayer.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            ownFirst = summary.player1Name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == own
        }
        link(summary, ownIsPlayer1: ownFirst == true)
    }

    /// The games of a coach match just played, seen from our player: the
    /// head start ("Later instappen") and the filled-in result have no score
    public mutating func link(coach match: Match, ownIsPlayer1: Bool) {
        var tracked: [HistoryGameScore] = []
        for game in match.completedGames {
            let winner = game.player1Score > game.player2Score ? Player.player1 : Player.player2
            tracked.append(HistoryGameScore(player1Score: game.player1Score, player2Score: game.player2Score, winner: winner.rawValue))
        }
        let games = TeamPartij.gamesSeenFromOwn(player1Before: match.player1GamesBefore, player2Before: match.player2GamesBefore,
                                                tracked: tracked, player1After: match.player1GamesAfter,
                                                player2After: match.player2GamesAfter, ownIsPlayer1: ownIsPlayer1)
        applyLink(id: match.id.uuidString, kind: "coach", player1Name: match.player1Name, player2Name: match.player2Name,
                  games: games, bestOf: match.bestOf, ownIsPlayer1: ownIsPlayer1)
    }

    /// The games of a referee match just played, seen from our player (the
    /// last game is still on the board when the match ends: `allGameResults`)
    public mutating func link(referee match: RefereeMatch, ownIsPlayer1: Bool) {
        var tracked: [HistoryGameScore] = []
        for game in match.allGameResults {
            tracked.append(HistoryGameScore(player1Score: game.player1Score, player2Score: game.player2Score, winner: game.winner.rawValue))
        }
        let games = TeamPartij.gamesSeenFromOwn(player1Before: match.player1GamesBefore, player2Before: match.player2GamesBefore,
                                                tracked: tracked, player1After: 0, player2After: 0, ownIsPlayer1: ownIsPlayer1)
        applyLink(id: match.id.uuidString, kind: "referee", player1Name: match.player1Name, player2Name: match.player2Name,
                  games: games, bestOf: match.bestOf, ownIsPlayer1: ownIsPlayer1)
    }

    /// Keeps the games as they are, but as a partij filled in by hand
    public mutating func unlink() {
        linkedMatchId = nil
        linkedKind = nil
        linkedOwnIsPlayer1 = nil
        trackingMatchId = nil
        trackingOwnIsPlayer1 = nil
        trackingFilledNames = nil
    }
}

/// The stand of a team match, seen from our team
public struct TeamMatchScore: Equatable, Sendable {
    public static let bonus = 3

    public let ownGames: Int
    public let theirGames: Int
    public let ownPartijen: Int
    public let theirPartijen: Int
    public let ownPoints: Int
    public let theirPoints: Int
    /// Partijen with at least one game
    public let partijenPlayed: Int
    /// All four partijen decided
    public let isComplete: Bool
    /// Every played game has its score, so rally points can break a tie
    public let pointsKnown: Bool
    /// Our team has no partij that was lost by not showing up
    public let ownTeamFull: Bool
    public let theirTeamFull: Bool
    /// Only when complete: true = we won, false = they did, nil = not decided (or a full tie)
    public let ownWon: Bool?
    /// The winner is a team that is not full: it gets no bonus points (art. 23.8)
    public let winnerNotFull: Bool
    public let ownCompetitionPoints: Int
    public let theirCompetitionPoints: Int

    init(partijen: [TeamPartij]) {
        var ownGames = 0
        var theirGames = 0
        var ownPartijen = 0
        var theirPartijen = 0
        var ownPoints = 0
        var theirPoints = 0
        var played = 0
        var decided = 0
        var pointsKnown = true
        var ownFull = true
        var theirFull = true
        for partij in partijen {
            if partij.ownMissing { ownFull = false }
            if partij.theirMissing { theirFull = false }
            ownGames += partij.ownGames
            theirGames += partij.theirGames
            ownPoints += partij.ownPoints
            theirPoints += partij.theirPoints
            if partij.hasEntry { played += 1 }
            if !partij.hasAllPoints { pointsKnown = false }
            if let won = partij.ownWon {
                decided += 1
                if won { ownPartijen += 1 } else { theirPartijen += 1 }
            }
        }
        let complete = partijen.count == 4 && decided == 4
        // SBN Algemeen competitiereglement art. 23: most partijen; equal → the
        // full team; both full → most games; equal → most points (when every
        // score is known); equal → who won E1. Both teams short: the reglement
        // says nothing, so no winner.
        var ownWon: Bool? = nil
        if complete {
            if ownPartijen != theirPartijen {
                ownWon = ownPartijen > theirPartijen
            } else if ownFull != theirFull {
                ownWon = ownFull
            } else if ownFull {
                if ownGames != theirGames {
                    ownWon = ownGames > theirGames
                } else if pointsKnown {
                    if ownPoints != theirPoints {
                        ownWon = ownPoints > theirPoints
                    } else {
                        for partij in partijen where partij.slot == 1 { ownWon = partij.ownWon }
                    }
                }
            }
        }
        let winnerShort = (ownWon == true && !ownFull) || (ownWon == false && !theirFull)
        self.ownGames = ownGames
        self.theirGames = theirGames
        self.ownPartijen = ownPartijen
        self.theirPartijen = theirPartijen
        self.ownPoints = ownPoints
        self.theirPoints = theirPoints
        self.partijenPlayed = played
        self.isComplete = complete
        self.pointsKnown = pointsKnown
        self.ownWon = ownWon
        self.ownTeamFull = ownFull
        self.theirTeamFull = theirFull
        self.winnerNotFull = winnerShort
        let bonus = winnerShort ? 0 : TeamMatchScore.bonus
        self.ownCompetitionPoints = ownGames + (ownWon == true ? bonus : 0)
        self.theirCompetitionPoints = theirGames + (ownWon == false ? bonus : 0)
    }
}

/// A team match: the SBN fixture (or one typed in) with its four partijen
public struct TeamMatch: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var date: Date
    public var home: String
    public var away: String
    /// Which of the two is our team
    public var ownSide: TeamSide
    /// `LeagueFixture.id` when the match came from Mijn team
    public var fixtureId: String?
    public var partijen: [TeamPartij]
    public var updatedAt: Date
    /// The live team match on the server (Live delen, or joined with a code)
    public var liveId: String?
    /// The key in the invitation: writes a partij, nothing more
    public var liveKey: String?
    /// Only on the phone that started the live page: ends it, changes its team names
    public var liveOwnerKey: String?
    /// 4.0 (docs/voorstel-teamwedstrijd-vinden-4.0.md): the live team match is
    /// only for the team and the opponent, not on the club screen and without a
    /// viewers' link until Live delen. Nil: a live page as before (public).
    public var liveTeamOnly: Bool?
    /// 4.0, on the phone that started it: the opponent's key (kept to register
    /// the live team match again when its registration is replaced)
    public var liveRefereeKey: String?
    /// 4.0, on an opponent's phone: joined with the referee key, and these are
    /// the partijen this phone may write (the ones the team referees). Nil: our
    /// own team's live team match, every partij may be written.
    public var refereeSlots: [Int]?
    /// The SBN team pages of home and away (`LeagueTeamLink.accountKey`), from
    /// the live page: the opponent's players without Mijn team on this phone
    public var homeSbnTeam: String?
    public var awaySbnTeam: String?

    public init(id: UUID = UUID(), date: Date, home: String, away: String, ownSide: TeamSide,
                fixtureId: String? = nil, partijen: [TeamPartij] = [], updatedAt: Date = Date(),
                liveId: String? = nil, liveKey: String? = nil, liveOwnerKey: String? = nil,
                liveTeamOnly: Bool? = nil, liveRefereeKey: String? = nil, refereeSlots: [Int]? = nil,
                homeSbnTeam: String? = nil, awaySbnTeam: String? = nil) {
        self.homeSbnTeam = homeSbnTeam
        self.awaySbnTeam = awaySbnTeam
        self.liveId = liveId
        self.liveKey = liveKey
        self.liveOwnerKey = liveOwnerKey
        self.liveTeamOnly = liveTeamOnly
        self.liveRefereeKey = liveRefereeKey
        self.refereeSlots = refereeSlots
        self.id = id
        self.date = date
        self.home = home
        self.away = away
        self.ownSide = ownSide
        self.fixtureId = fixtureId
        // Always the four slots E1–E4, in order; missing ones start empty
        var slots: [TeamPartij] = []
        for slot in 1...4 {
            var found: TeamPartij? = nil
            for partij in partijen where partij.slot == slot { found = partij }
            slots.append(found ?? TeamPartij(slot: slot))
        }
        self.partijen = slots
        self.updatedAt = updatedAt
    }

    /// The same match with exactly the four slots E1–E4 in order, also when a
    /// file has too few, too many or doubled ones (decoding does not go
    /// through `init`)
    public func normalized() -> TeamMatch {
        TeamMatch(id: id, date: date, home: home, away: away, ownSide: ownSide, fixtureId: fixtureId,
                  partijen: partijen, updatedAt: updatedAt, liveId: liveId, liveKey: liveKey,
                  liveOwnerKey: liveOwnerKey, liveTeamOnly: liveTeamOnly, liveRefereeKey: liveRefereeKey,
                  refereeSlots: refereeSlots, homeSbnTeam: homeSbnTeam, awaySbnTeam: awaySbnTeam)
    }

    /// The SBN team page of one side: kept from the live page, else from Mijn
    /// team (our own team's link, or the opponent in the standings of its poule)
    public func sbnTeam(of side: TeamSide, in team: LeagueTeamSnapshot?) -> String? {
        if let kept = side == TeamSide.home ? homeSbnTeam : awaySbnTeam { return kept }
        guard let team else { return nil }
        if side == ownSide {
            guard TeamMatch.sameTeam(side == TeamSide.home ? self.home : self.away, team.name) else { return nil }
            return (try? LeagueTeamLink(team.source.absoluteString))?.accountKey
        }
        return LeagueOpponent.link(for: self, in: team)?.accountKey
    }

    /// A match of Mijn team: our side follows from the team's name
    public static func from(fixture: LeagueFixture, ownTeam: String) -> TeamMatch {
        let side: TeamSide = TeamMatch.sameTeam(fixture.home, ownTeam) ? .home : .away
        return TeamMatch(date: fixture.date, home: fixture.home, away: fixture.away, ownSide: side, fixtureId: fixture.id)
    }

    /// The same team, also when one name came through the live page: the
    /// server keeps letters, digits, spaces and -'.&()+ and at most 40
    /// characters ("Sluipers, RLT & SV De 1" arrives as "Sluipers RLT & SV De 1",
    /// 7 November 2026). Both names go through that, then case, spaces and
    /// marks are left out of the comparison.
    public static func sameTeam(_ a: String, _ b: String) -> Bool {
        teamKey(a) == teamKey(b)
    }

    static func teamKey(_ name: String) -> String {
        // As the live server's cleanTeamName (server/live-worker/src/validate.js)
        var kept = ""
        var lastWasSpace = true
        for character in name {
            let digit = "0123456789".contains(character)
            if LiveNames.isLetter(character) || digit || "-'.&()+".contains(character) {
                kept += String(character)
                lastWasSpace = false
            } else if character == " " || character == "\t" || character == "\n" {
                if !lastWasSpace { kept += " " }
                lastWasSpace = true
            }
        }
        let trimmed = kept.trimmingCharacters(in: .whitespaces)
        let cut = String(trimmed.prefix(40))
        var key = ""
        for character in cut.lowercased() where LiveNames.isLetter(character) || "0123456789".contains(character) {
            key += String(character)
        }
        return key
    }

    public var ownName: String { ownSide == .home ? home : away }
    public var opponentName: String { ownSide == .home ? away : home }
    /// "All Inn Squash 8 – Squash Delft 8"
    public var title: String { "\(home) – \(away)" }

    public var score: TeamMatchScore { TeamMatchScore(partijen: partijen) }
    public var isComplete: Bool { score.isComplete }

    public func partij(_ slot: Int) -> TeamPartij {
        for partij in partijen where partij.slot == slot { return partij }
        return TeamPartij(slot: slot)
    }

    /// Replaces the partij with the same slot
    public mutating func update(_ partij: TeamPartij) {
        var ours = cleaned(partij)
        ours.fromLive = nil
        ours.liveOwnPoints = nil
        ours.liveTheirPoints = nil
        var replaced = false
        for index in 0..<partijen.count where partijen[index].slot == ours.slot {
            partijen[index] = ours
            replaced = true
        }
        if !replaced { partijen.append(ours) }
        updatedAt = Date()
    }

    // Default names: nothing filled in = "Squash Delft 8 E1"

    /// The name of our player in this slot when none is filled in
    public func defaultOwnName(_ slot: Int) -> String { "\(ownName) E\(slot)" }
    public func defaultOpponentName(_ slot: Int) -> String { "\(opponentName) E\(slot)" }
    /// The name to show: the real one, or the default ("Squash Delft 8 E1")
    public func ownDisplayName(_ partij: TeamPartij) -> String {
        partij.ownPlayer.isEmpty ? defaultOwnName(partij.slot) : partij.ownPlayer
    }
    public func opponentDisplayName(_ partij: TeamPartij) -> String {
        partij.opponentPlayer.isEmpty ? defaultOpponentName(partij.slot) : partij.opponentPlayer
    }

    /// A partij whose "names" are just the defaults gets empty names again, so
    /// filling them in later works and the defaults follow a renamed team
    public func cleaned(_ partij: TeamPartij) -> TeamPartij {
        var result = partij
        if TeamMatch.sameTeam(result.ownPlayer, defaultOwnName(partij.slot)) { result.ownPlayer = "" }
        if TeamMatch.sameTeam(result.opponentPlayer, defaultOpponentName(partij.slot)) { result.opponentPlayer = "" }
        return result
    }

    public var isLive: Bool { liveId != nil && liveKey != nil }

    /// The Worker removes a live team match `TEAM_IDLE_MINUTES` (a day) after
    /// the last update of any partij; the phone keeps its key until Live
    /// stoppen or a "gone". Until then this says whether the page can still be
    /// there: live, not complete, and changed within that window.
    public static let liveIdleInterval: TimeInterval = 24.0 * 60.0 * 60.0  // Double literals: Skip makes 24 * 60 * 60 an Int
    public func isProbablyLive(now: Date = Date()) -> Bool {
        isLive && !isComplete && now.timeIntervalSince(updatedAt) < TeamMatch.liveIdleInterval
    }

    /// Partijen filled in on another phone and taken in from the live page
    public var teammatePartijen: Int {
        var count = 0
        for partij in partijen where partij.hasEntry && partij.fromLive == true { count += 1 }
        return count
    }

    /// Partijen filled in on this phone
    public var ownPartijen: Int {
        var count = 0
        for partij in partijen where partij.hasEntry && partij.fromLive != true { count += 1 }
        return count
    }

    /// Joined with an invitation and nothing of ours on it yet: the screen says what to do
    public var needsOwnPartij: Bool { isLive && !isLiveOwner && ownPartijen == 0 }
    /// This phone started the live page (and may end it)
    public var isLiveOwner: Bool { isLive && liveOwnerKey != nil }

    /// 4.0: live for the team and the opponent only (not on the club screen, no viewers' link yet)
    public var isTeamOnly: Bool { isLive && liveTeamOnly == true }
    /// 4.0: joined as the opponent, with the referee key
    public var isOpponentCopy: Bool { isLive && refereeSlots != nil }

    /// Whether this phone may put this partij on the live page: every partij,
    /// also on the opponent's copy since 4.2 (Gerd-Jan, 2 December 2026: one
    /// page for both teams, each fills in what it keeps), unless the owner took
    /// the opponent off (no refereed partijen left)
    public func mayWriteLive(_ slot: Int) -> Bool {
        guard let slots = refereeSlots else { return true }
        return !slots.isEmpty && slot >= 1 && slot <= 4
    }

    /// The live state ends here (stopped, left, or gone on the server): all keys go
    public mutating func clearLiveState() {
        liveId = nil
        liveKey = nil
        liveOwnerKey = nil
        liveTeamOnly = nil
        liveRefereeKey = nil
        refereeSlots = nil
        // Nobody tells this copy how a game under way went on
        for index in 0..<partijen.count where partijen[index].liveOwnPoints != nil || partijen[index].liveTheirPoints != nil {
            partijen[index].liveOwnPoints = nil
            partijen[index].liveTheirPoints = nil
            // A partij that was only a game under way holds nothing any more
            if partijen[index].fromLive == true && !partijen[index].hasEntry {
                partijen[index] = TeamPartij(slot: partijen[index].slot, playOrder: partijen[index].playOrder)
            }
        }
    }

    /// The partij a coach or referee match in progress was started for, if any
    public func partijTracking(matchId: String) -> TeamPartij? {
        for partij in partijen where partij.trackingMatchId == matchId { return partij }
        return nil
    }

    /// Remembers that the tracked match `matchId` was started for this partij;
    /// a partij has one tracked match at a time
    /// The names the match was started with go into the partij too (the
    /// defaults stay empty), so a resumed match keeps them
    public mutating func startTracking(slot: Int, matchId: String, ownIsPlayer1: Bool,
                                       ownPlayer: String? = nil, opponentPlayer: String? = nil) {
        var partij = partij(slot)
        let hadNames = !partij.ownPlayer.isEmpty || !partij.opponentPlayer.isEmpty
        partij.trackingMatchId = matchId
        partij.trackingOwnIsPlayer1 = ownIsPlayer1
        if let ownPlayer, !partij.hasEntry { partij.ownPlayer = ownPlayer }
        if let opponentPlayer, !partij.hasEntry { partij.opponentPlayer = opponentPlayer }
        // Remembered while the partij was started again; names that were there stay
        if !hadNames && !partij.hasEntry { partij.trackingFilledNames = true }
        update(partij)
    }

    /// The tracked match was thrown away or stopped without a result: it is no
    /// longer "in progress" for its partij. A partij that got its names from
    /// that match and has no game is empty again (Gerd-Jan, 21 November 2026:
    /// a match started and deleted stayed in the team overview).
    public mutating func stopTracking(matchId: String) {
        for index in 0..<partijen.count where partijen[index].trackingMatchId == matchId {
            partijen[index].trackingMatchId = nil
            partijen[index].trackingOwnIsPlayer1 = nil
            if partijen[index].trackingFilledNames == true && !partijen[index].hasEntry {
                partijen[index].ownPlayer = ""
                partijen[index].opponentPlayer = ""
            }
            partijen[index].trackingFilledNames = nil
            updatedAt = Date()
        }
    }

    /// The partij a tracked match is linked to, if any
    public func partijLinked(to matchId: String) -> TeamPartij? {
        for partij in partijen where partij.linkedMatchId == matchId { return partij }
        return nil
    }

    // Home – away orientation for display and the SBN comparison

    public var homeGames: Int { ownSide == .home ? score.ownGames : score.theirGames }
    public var awayGames: Int { ownSide == .home ? score.theirGames : score.ownGames }
    public var homePartijen: Int { ownSide == .home ? score.ownPartijen : score.theirPartijen }
    public var awayPartijen: Int { ownSide == .home ? score.theirPartijen : score.ownPartijen }
    public var homeCompetitionPoints: Int { ownSide == .home ? score.ownCompetitionPoints : score.theirCompetitionPoints }
    public var awayCompetitionPoints: Int { ownSide == .home ? score.theirCompetitionPoints : score.ownCompetitionPoints }

    /// The winning team's name, once decided
    public var winnerName: String? {
        guard let ownWon = score.ownWon else { return nil }
        return ownWon ? ownName : opponentName
    }

    /// "9-7" in games, home first
    public var gamesText: String { "\(homeGames)-\(awayGames)" }

    /// "Stand" while playing, "Uitslag" when the four partijen are decided
    public var statusText: String {
        let current = score
        if current.isComplete {
            if let winner = winnerName { return L10n.text("%@ wint %@", "\(winner)", "\(gamesText)") }
            return L10n.text("Gelijkspel %@", "\(gamesText)")
        }
        if current.partijenPlayed == 0 { return L10n.text("Nog niet begonnen") }
        return L10n.text("Stand %@ · %@ van 4 partijen", "\(gamesText)", "\(current.partijenPlayed)")
    }
}
