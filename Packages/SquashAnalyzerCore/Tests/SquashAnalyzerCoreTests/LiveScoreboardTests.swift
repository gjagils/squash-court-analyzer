import XCTest
import Foundation
@testable import SquashAnalyzerCore

// Het scorebord in de app: de stand van een gevolgde wedstrijd lezen, de
// laatste stand bewaren als lezen mislukt, en wat het scherm ervan afleidt.
final class LiveScoreboardTests: XCTestCase {

    static func snapshot(score: [Int], games: [[Int]] = [[11, 8]], gamesWon: [Int] = [1, 0],
                         status: LiveStatus = LiveStatus.playing, winner: Int? = nil) -> LiveSnapshot {
        LiveSnapshot(p1: "Jan", p2: "Piet", bestOf: 5, games: games, score: score, gamesWon: gamesWon,
                     server: 1, side: "R", status: status, winner: winner)
    }

    @MainActor
    func testReadsTheStandAndKeepsItWhenAReadFails() async {
        let transport = FakeScoreboardTransport()
        let target = LiveFollowTarget(id: "abcdefgh2345", server: LiveFollowLink.defaultServer)
        let board = LiveScoreboard(target: target, transport: transport)
        XCTAssertEqual(board.phase, LiveScoreboardPhase.loading)
        XCTAssertFalse(board.hasStand)

        await board.refresh()
        XCTAssertEqual(transport.urls.last, "https://live.squashanalyzer.com/api/live/abcdefgh2345")
        XCTAssertEqual(board.phase, LiveScoreboardPhase.live)
        XCTAssertEqual(board.snapshot?.score, [3, 2])
        XCTAssertEqual(board.title, "Jan – Piet")

        transport.single = "{\"snapshot\":{\"p1\":\"Jan\",\"p2\":\"Piet\",\"bestOf\":5,\"games\":[[11,8]],\"score\":[4,2],\"gamesWon\":[1,0],\"server\":1,\"side\":\"L\",\"status\":\"playing\"},\"updatedAt\":2}"
        await board.refresh()
        XCTAssertEqual(board.snapshot?.score, [4, 2])

        // No connection: the last stand stays
        transport.fails = true
        await board.refresh()
        XCTAssertEqual(board.phase, LiveScoreboardPhase.lost)
        XCTAssertEqual(board.snapshot?.score, [4, 2])
        XCTAssertFalse(board.isOver)

        XCTAssertEqual(board.nextDelay, 4.0)

        // A server error is no end either; the next read waits longer each time, up to 30 seconds
        transport.fails = false
        transport.status = 500
        await board.refresh()
        XCTAssertEqual(board.phase, LiveScoreboardPhase.lost)
        XCTAssertEqual(board.nextDelay, 8.0)
        await board.refresh()
        await board.refresh()
        await board.refresh()
        XCTAssertEqual(board.nextDelay, 30.0)

        // Back again: every 2 seconds
        transport.status = 200
        await board.refresh()
        XCTAssertEqual(board.phase, LiveScoreboardPhase.live)
        XCTAssertEqual(board.nextDelay, 2.0)

        // The session is gone: ended, with the last stand
        transport.status = 404
        await board.refresh()
        XCTAssertEqual(board.phase, LiveScoreboardPhase.ended)
        XCTAssertEqual(board.snapshot?.score, [4, 2])
        XCTAssertTrue(board.isOver)
    }

    @MainActor
    func testAMatchThatIsGoneAtTheFirstReadIsNotFound() async {
        let transport = FakeScoreboardTransport()
        transport.status = 404
        let board = LiveScoreboard(target: LiveFollowTarget(id: "abcdefgh2345", server: LiveFollowLink.defaultServer),
                                   transport: transport)
        await board.refresh()
        XCTAssertEqual(board.phase, LiveScoreboardPhase.notFound)
        XCTAssertFalse(board.hasStand)
        XCTAssertTrue(board.isOver)
        // run() stops by itself
        await board.run()
        XCTAssertEqual(transport.urls.count, 2)
    }

    @MainActor
    func testReadsATeamMatch() async {
        let transport = FakeScoreboardTransport()
        let target = LiveFollowTarget(id: "abcdefgh2345", server: LiveFollowLink.defaultServer, kind: "team")
        let board = LiveScoreboard(target: target, transport: transport)
        await board.refresh()
        XCTAssertEqual(transport.urls.last, "https://live.squashanalyzer.com/api/team/abcdefgh2345")
        XCTAssertEqual(board.phase, LiveScoreboardPhase.live)
        XCTAssertNil(board.snapshot)
        XCTAssertEqual(board.stand?.homeGames, 4)
        XCTAssertEqual(board.stand?.partij(2)?.score, [7, 5])
        XCTAssertEqual(board.title, "All Inn 8 – Delft 8")
        XCTAssertFalse(board.isFinished)
    }

    @MainActor
    func testWithoutATransportTheBoardIsLost() async {
        let board = LiveScoreboard(target: LiveFollowTarget(id: "abcdefgh2345", server: LiveFollowLink.defaultServer))
        await board.refresh()
        XCTAssertEqual(board.phase, LiveScoreboardPhase.lost)
    }

    func testGameRowsAndGameNumber() {
        let playing = LiveScoreboardTests.snapshot(score: [9, 7], games: [[11, 8], [9, 11], [11, 6]], gamesWon: [2, 1])
        XCTAssertEqual(playing.gameNumber, 4)
        let rows = playing.scoreboardGames
        XCTAssertEqual(rows.count, 4)
        XCTAssertEqual(rows[1].winner, 2)
        XCTAssertEqual(rows[3], LiveScoreboardGame(id: 4, p1: 9, p2: 7, current: true))
        XCTAssertEqual(rows[3].winner, 0)
        XCTAssertTrue(playing.isServing(1))
        XCTAssertFalse(playing.isServing(2))

        // Between games: no row for a game under way, and the game just played is named
        let between = LiveScoreboardTests.snapshot(score: [11, 6], games: [[11, 8], [9, 11], [11, 6]], gamesWon: [2, 1],
                                                   status: LiveStatus.between)
        XCTAssertEqual(between.scoreboardGames.count, 3)
        XCTAssertEqual(between.gameNumber, 3)
        XCTAssertFalse(between.isServing(1))

        let warmup = LiveScoreboardTests.snapshot(score: [0, 0], games: [], gamesWon: [0, 0], status: LiveStatus.warmup)
        XCTAssertTrue(warmup.scoreboardGames.isEmpty)
        XCTAssertEqual(warmup.gameNumber, 1)
    }

    func testGameBallAndMatchBall() {
        let gameBall = LiveScoreboardTests.snapshot(score: [10, 8], games: [[11, 8]], gamesWon: [1, 0])
        XCTAssertEqual(gameBall.gameBallPlayer, 1)
        XCTAssertFalse(gameBall.isMatchBall)

        let matchBall = LiveScoreboardTests.snapshot(score: [8, 10], games: [[8, 11], [9, 11]], gamesWon: [0, 2])
        XCTAssertEqual(matchBall.gameBallPlayer, 2)
        XCTAssertTrue(matchBall.isMatchBall)

        // 10-10: two clear, nobody is on game ball
        let level = LiveScoreboardTests.snapshot(score: [10, 10])
        XCTAssertNil(level.gameBallPlayer)

        let finished = LiveScoreboardTests.snapshot(score: [11, 6], games: [[11, 8], [11, 9], [11, 6]], gamesWon: [3, 0],
                                                    status: LiveStatus.finished, winner: 1)
        XCTAssertNil(finished.gameBallPlayer)
        XCTAssertTrue(finished.isFinished)
        XCTAssertEqual(finished.scoreboardGames.count, 3)
    }
}

final class FakeScoreboardTransport: LiveTransport, @unchecked Sendable {
    var urls: [String] = []
    var status = 200
    var fails = false
    var single = "{\"snapshot\":{\"p1\":\"Jan\",\"p2\":\"Piet\",\"bestOf\":5,\"games\":[[11,8]],\"score\":[3,2],\"gamesWon\":[1,0],\"server\":1,\"side\":\"R\",\"status\":\"playing\"},\"updatedAt\":1,\"photos\":[false,false],\"photoVersion\":0}"
    var team = "{\"team\":{\"home\":\"All Inn 8\",\"away\":\"Delft 8\",\"date\":1760000000000},\"partijen\":{\"1\":{\"p1\":\"Gerd-Jan\",\"p2\":\"\",\"bestOf\":5,\"games\":[[11,8],[11,4],[11,9]],\"score\":[11,9],\"gamesWon\":[3,0],\"server\":1,\"side\":\"R\",\"status\":\"finished\",\"winner\":1},\"2\":{\"p1\":\"Paul\",\"p2\":\"Mark\",\"bestOf\":5,\"games\":[[11,6]],\"score\":[7,5],\"gamesWon\":[1,0],\"server\":2,\"side\":\"L\",\"status\":\"playing\"}},\"updatedAt\":1}"

    func send(method: String, url: URL, headers: [String: String], body: Data?) async throws -> AITransportResponse {
        urls.append(url.absoluteString)
        if fails { throw LiveShareError.noConnection }
        let json = url.absoluteString.contains("/api/team/") ? team : single
        return AITransportResponse(status: status, body: json.data(using: String.Encoding.utf8) ?? Data())
    }
}
