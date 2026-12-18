import XCTest
import Foundation
@testable import SquashAnalyzerCore

@MainActor
final class TestLeagueTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "TestLeagueTests-\(UUID().uuidString)")
        Features.shared.testerTools = true
    }

    override func tearDown() {
        Features.shared.testerTools = false
    }

    private func date(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = TimeZone.current
        return formatter.date(from: text)!
    }

    func testEveryEveningAMatchAtEightWithTheDayInItsNumber() throws {
        let now = date("2026-12-03 10:15")
        let home = try XCTUnwrap(TestLeague.snapshot(for: TestLeague.homeLink, now: now))
        let away = try XCTUnwrap(TestLeague.snapshot(for: TestLeague.awayLink, now: now))
        XCTAssertEqual(home.name, "Test Thuis")
        XCTAssertEqual(away.name, "Test Uit")
        XCTAssertEqual(home.fixtures, away.fixtures)
        let today = try XCTUnwrap(home.fixtures.first { fixture in fixture.id.hasSuffix("/20261203") })
        XCTAssertEqual(today.date, date("2026-12-03 20:00"))
        XCTAssertEqual(today.home, "Test Thuis")
        XCTAssertEqual(today.id, "/league/\(TestLeague.leagueID)/team-match/20261203")
        XCTAssertEqual(TeamFinding.normalizedFixture(today.id), today.id, "passes the fixture check")
        XCTAssertEqual(home.fixtures.count, 17)
        XCTAssertEqual(home.players.count, 4)
        XCTAssertNotNil(LeagueOpponent.link(for: today, in: home), "the opponent is found in the standings")
        XCTAssertNil(TestLeague.snapshot(for: try LeagueTeamLink("https://sbn.toernooi.nl/league/\(TestLeague.leagueID)/team/3")))
    }

    func testTheTestTeamsNeverGoToSBN() async throws {
        let loader = FakeLoader(pages: [])
        let fetcher = LeagueTeamFetcher(loader: loader)
        let team = try await fetcher.fetch(TestLeague.awayLink)
        XCTAssertEqual(team.name, "Test Uit")
        let players = try await fetcher.players(of: TestLeague.homeLink)
        XCTAssertEqual(players.first?.name, "Anna Thuis")
        let teams = try await fetcher.teams(of: TestLeague.club)
        XCTAssertEqual(teams.map { team in team.name }, ["Test Thuis", "Test Uit"])
        XCTAssertTrue(loader.requests.isEmpty)
    }

    func testOnlyTestersFindTheTestCompetition() async throws {
        let fetcher = LeagueTeamFetcher(loader: FakeLoader(pages: []))
        let found = try await fetcher.searchClubs("test")
        XCTAssertEqual(found.first?.id, TestLeague.clubID, "also when SBN does not answer")
        XCTAssertFalse(TestLeague.matches(search: "All Inn"))
        Features.shared.testerTools = false
        XCTAssertFalse(TestLeague.matches(search: "test"))
    }

    func testATestTeamIsFetchedAtOnceAlsoRightAfterAnotherTeam() throws {
        let now = Date()
        XCTAssertTrue(LeagueTeamRefresh.shouldFetch(TestLeague.homeLink, cached: nil, lastAttempt: now.addingTimeInterval(-5), now: now))
        let real = try LeagueTeamLink("https://sbn.toernooi.nl/league/E035D752-EA4C-446D-82CF-0016EFF20E6C/team/113")
        XCTAssertFalse(LeagueTeamRefresh.shouldFetch(real, cached: nil, lastAttempt: now.addingTimeInterval(-5), now: now))
    }

    func testTheTesterClockPretendsTheMatchIsHalfAnHourAway() {
        let real = date("2026-12-03 10:00")
        XCTAssertEqual(TesterClock.now(defaults: defaults, real: real), real)
        TesterClock.pretend(start: date("2026-12-03 20:00"), defaults: defaults, real: real)
        XCTAssertEqual(TesterClock.now(defaults: defaults, real: real), date("2026-12-03 19:30"))
        XCTAssertEqual(TesterClock.now(defaults: defaults, real: real.addingTimeInterval(600)), date("2026-12-03 19:40"))
        // It stops by itself after four hours
        XCTAssertEqual(TesterClock.now(defaults: defaults, real: real.addingTimeInterval(4.5 * 3600)), real.addingTimeInterval(4.5 * 3600))
        // Never without tester tools
        Features.shared.testerTools = false
        XCTAssertFalse(TesterClock.isActive(defaults: defaults, real: real))
        Features.shared.testerTools = true
        TesterClock.reset(defaults: defaults)
        XCTAssertFalse(TesterClock.isActive(defaults: defaults, real: real))
    }

    func testWithThePretendedTimeBothTestTeamsFindTheEveningsMatch() throws {
        let real = date("2026-12-03 10:00")
        let home = try XCTUnwrap(TestLeague.snapshot(for: TestLeague.homeLink, now: real))
        let next = try XCTUnwrap(TesterClock.nextFixture(in: home.fixtures, real: real))
        XCTAssertTrue(next.id.hasSuffix("/20261203"))
        TesterClock.pretend(start: next.date, defaults: defaults, real: real)
        let now = TesterClock.now(defaults: defaults, real: real)
        let context = TeamFindingContext(client: AccountClient(baseURL: "https://account.test", transport: FakeFindingTransport()), token: "t",
                                         teamKey: TestLeague.awayLink.accountKey)
        for name in [TestLeague.homeName, TestLeague.awayName] {
            let fixture = TeamFinding.autoStartFixture(fixtures: home.fixtures, matches: [], context: context, ownTeamName: name,
                                                       defaults: defaults, now: now)
            XCTAssertEqual(fixture?.id, next.id, name)
        }
    }

    func testSevenTapsInARowSwitchTheTesterToolsForThisPhone() {
        TesterUnlock.builtIn = false
        TesterUnlock.apply(defaults: defaults)
        XCTAssertFalse(Features.shared.testerTools)
        let start = Date(timeIntervalSince1970: 1_800_000_000.0)
        // Six taps, a pause, then seven: only the second row counts
        for index in 0..<6 { XCTAssertNil(TesterUnlock.tap(defaults: defaults, now: start.addingTimeInterval(Double(index)))) }
        let later = start.addingTimeInterval(60.0)
        for index in 0..<6 { XCTAssertNil(TesterUnlock.tap(defaults: defaults, now: later.addingTimeInterval(Double(index) * 0.5))) }
        XCTAssertEqual(TesterUnlock.tap(defaults: defaults, now: later.addingTimeInterval(3.0)), true)
        XCTAssertTrue(Features.shared.testerTools)
        XCTAssertTrue(TesterUnlock.isUnlocked(defaults: defaults))
        // Seven more: off again, and the pretended match evening goes too
        TesterClock.pretend(start: later.addingTimeInterval(7200.0), defaults: defaults, real: later)
        let again = later.addingTimeInterval(10.0)
        var last: Bool? = nil
        for index in 0..<7 { last = TesterUnlock.tap(defaults: defaults, now: again.addingTimeInterval(Double(index) * 0.5)) }
        XCTAssertEqual(last, false)
        XCTAssertFalse(Features.shared.testerTools)
        XCTAssertNil(defaults.object(forKey: "testerClockOffset"))
        // A TestFlight or debug build keeps them whatever the taps say
        TesterUnlock.builtIn = true
        TesterUnlock.apply(defaults: defaults)
        XCTAssertTrue(Features.shared.testerTools)
        TesterUnlock.builtIn = false
    }
}
