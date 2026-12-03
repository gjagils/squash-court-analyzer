import Foundation
import XCTest
@testable import SquashAnalyzerCore

/// "Aanmelden achteraf" (4.2 build 2): a page started before the account was
/// complete is registered once the account has a team
final class TeamFindingLeftoverTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_793_181_600.0)
    private let league = "0a1b2c3d-0000-4000-8000-0000000000aa"
    private var fixture: String { "/league/\(league)/team-match/9001" }
    private var stored: String { "/league/\(league.uppercased())/team-match/9001" }

    @MainActor private func store() -> JSONFileTeamMatchStore {
        JSONFileTeamMatchStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("leftover-\(UUID().uuidString)"))
    }

    private func context(_ transport: FakeFindingTransport) -> TeamFindingContext {
        TeamFindingContext(client: AccountClient(baseURL: "https://account.test", transport: transport), token: "t",
                           teamKey: "\(league.uppercased())/501")
    }

    @MainActor private func live(_ transport: FakeFindingTransport) -> TeamLive {
        let live = TeamLive(transport: transport)
        live.baseURL = "https://live.test"
        return live
    }

    /// A page this phone made itself, never registered
    private func ownPage() -> TeamMatch {
        var match = TeamMatch(date: day, home: "Squash City 2", away: "Bevo 3", ownSide: TeamSide.home, fixtureId: fixture)
        match.liveId = "mylive234567"
        match.liveKey = "MyK3yMyK3yMyK3yMyK3yMyK3y"
        match.liveOwnerKey = "MY0wn3rMY0wn3rMY0wn3rMY0wn"
        match.liveRefereeKey = "R3f3r33R3f3r33R3f3r33R3f3r33"
        return match
    }

    private var programme: [LeagueFixture] {
        [LeagueFixture(id: fixture, date: day, home: "Squash City 2", away: "Bevo 3", score: nil,
                       url: URL(string: "https://sbn.toernooi.nl" + fixture)!)]
    }

    @MainActor private func run(_ transport: FakeFindingTransport, _ teamStore: JSONFileTeamMatchStore,
                                now: Date? = nil) async -> [TeamFindingResult] {
        let defaults = UserDefaults(suiteName: "leftover-\(UUID().uuidString)")!
        return await TeamFinding.registerLeftovers(context: context(transport), fixtures: programme, store: teamStore,
                                                   live: live(transport), defaults: defaults,
                                                   now: now ?? day.addingTimeInterval(-3600.0))
    }

    @MainActor
    func testAnUnregisteredPageIsRegisteredOnceTheAccountHasATeam() async throws {
        let transport = FakeFindingTransport()
        let teamStore = store()
        try await teamStore.save(ownPage())
        let joined = await run(transport, teamStore)
        XCTAssertTrue(joined.isEmpty)
        let register = transport.requests.first { request in request.method == "PUT" && request.url.contains("/me/team/lives") }
        let sent = try JSONDecoder().decode(TeamLiveRegistration.self, from: Data((register?.body ?? "").utf8))
        XCTAssertEqual(sent.fixture, stored)
        XCTAssertEqual(sent.liveId, "mylive234567")
        XCTAssertEqual(sent.writeKey, "MyK3yMyK3yMyK3yMyK3yMyK3y")
        XCTAssertEqual(transport.count("DELETE", "/api/team"), 0, "the page stays")
    }

    @MainActor
    func testARegisteredPageIsLeftAlone() async throws {
        let transport = FakeFindingTransport()
        transport.lives = "[" + transport.listing(fixture: stored, liveId: "mylive234567", writeKey: "MyK3yMyK3yMyK3yMyK3yMyK3y", own: true) + "]"
        let teamStore = store()
        try await teamStore.save(ownPage())
        _ = await run(transport, teamStore)
        XCTAssertEqual(transport.count("PUT", "/me/team/lives"), 0)
    }

    @MainActor
    func testATeammatesPageIsJoinedAndOursStops() async throws {
        let transport = FakeFindingTransport()
        transport.lives = "[" + transport.listing(fixture: stored, liveId: "keeslive2345", writeKey: "K33sK33sK33sK33sK33sK33s", own: true) + "]"
        transport.roles["K33sK33sK33sK33sK33sK33s"] = "{\"role\":\"writer\"}"
        let teamStore = store()
        try await teamStore.save(ownPage())
        let joined = await run(transport, teamStore)
        XCTAssertEqual(joined.first?.outcome, TeamFindingOutcome.joined("Kees"))
        XCTAssertEqual(transport.count("PUT", "/me/team/lives"), 0)
        XCTAssertEqual(transport.count("DELETE", "/api/team/mylive234567"), 1, "our own page goes")
        let saved = try await teamStore.loadAll()
        XCTAssertEqual(saved.first?.liveId, "keeslive2345")
        XCTAssertNil(saved.first?.liveOwnerKey)
    }

    @MainActor
    func testATeammateWhoRegisteredFirstMeanwhileIsJoined() async throws {
        let transport = FakeFindingTransport()
        transport.registerStatus = 409
        transport.firstListing = transport.listing(fixture: stored, liveId: "keeslive2345", writeKey: "K33sK33sK33sK33sK33sK33s", own: true)
        transport.roles["K33sK33sK33sK33sK33sK33s"] = "{\"role\":\"writer\"}"
        let teamStore = store()
        try await teamStore.save(ownPage())
        let joined = await run(transport, teamStore)
        XCTAssertEqual(joined.first?.outcome, TeamFindingOutcome.joined("Kees"))
        let saved = try await teamStore.loadAll()
        XCTAssertEqual(saved.first?.liveId, "keeslive2345")
    }

    @MainActor
    func testAPartijBeingScoredWaitsForTheNextRound() async throws {
        let transport = FakeFindingTransport()
        transport.lives = "[" + transport.listing(fixture: stored, liveId: "keeslive2345", writeKey: "K33sK33sK33sK33sK33sK33s", own: true) + "]"
        transport.roles["K33sK33sK33sK33sK33sK33s"] = "{\"role\":\"writer\"}"
        var page = ownPage()
        page.partijen[0].trackingMatchId = "running"
        let teamStore = store()
        try await teamStore.save(page)
        let joined = await run(transport, teamStore)
        XCTAssertTrue(joined.isEmpty)
        XCTAssertEqual(transport.count("DELETE", "/api/team"), 0)
    }

    @MainActor
    func testAMatchFarAwayOrAnOpponentCopyIsNotAsked() async throws {
        let transport = FakeFindingTransport()
        let teamStore = store()
        try await teamStore.save(ownPage())
        _ = await run(transport, teamStore, now: day.addingTimeInterval(-5.0 * 86400.0))
        XCTAssertEqual(transport.count("GET", "/me/team/lives"), 0)
        var copy = ownPage()
        copy.refereeSlots = [2, 3]
        let otherStore = store()
        try await otherStore.save(copy)
        _ = await run(transport, otherStore)
        XCTAssertEqual(transport.count("GET", "/me/team/lives"), 0)
    }
}
