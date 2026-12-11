import XCTest
import Foundation
@testable import SquashAnalyzerCore

/// The players of Mijn team into Spelers, marked "In mijn team", once per team link
final class TeamRosterSyncTests: XCTestCase {

    /// These tests check the Dutch texts, whatever language the test machine has
    override func setUp() {
        super.setUp()
        AppLanguageOverride.shared.language = AppLanguage.dutch
    }
    private final class MemoryStore: PlayerProfileStore, @unchecked Sendable {
        var players: [PlayerProfile]
        init(_ players: [PlayerProfile] = []) { self.players = players }
        func loadPlayers() async throws -> [PlayerProfile] { players }
        func savePlayer(_ player: PlayerProfile) async throws { players.append(player) }
        func deletePlayer(_ id: String) async throws { players = players.filter { other in other.id != id } }
    }

    private func defaults() -> UserDefaults {
        let suite = "rostersync-\(UUID().uuidString)"
        return UserDefaults(suiteName: suite)!
    }

    private func snapshot(_ names: [String], link: String = "https://sbn.toernooi.nl/team/1") -> LeagueTeamSnapshot {
        var players: [LeaguePlayer] = []
        for (index, name) in names.enumerated() { players.append(LeaguePlayer(id: "p\(index)", name: name, record: "1-0")) }
        return LeagueTeamSnapshot(source: URL(string: link)!, name: "All Inn Squash 8", competition: "SBN", division: "1e klasse",
                                  rank: 1, played: 1, points: 3, fixtures: [], players: players)
    }

    @MainActor
    func testNewPlayersAreMadeAndMarkedAndAnExistingOneOnlyGetsTheMark() async {
        let defaults = defaults()
        let existing = PlayerProfile(name: "Gerd-Jan", coachingNotes: "Linkshandig")
        let store = MemoryStore([existing])
        let added = await TeamRosterSync.run(snapshot(["gerd-jan", "Gerrie Ananias"]), store: store, in: defaults)
        XCTAssertEqual(added, 1)
        XCTAssertEqual(store.players.count, 2)
        XCTAssertEqual(store.players[0].coachingNotes, "Linkshandig", "the existing player is untouched")
        let ids = TeamRoster.ids(in: defaults)
        XCTAssertEqual(ids.count, 2)
        XCTAssertTrue(ids.contains(existing.id))
    }

    @MainActor
    func testItRunsOncePerTeamLink() async {
        let defaults = defaults()
        let store = MemoryStore()
        let first = await TeamRosterSync.run(snapshot(["Piet"]), store: store, in: defaults)
        XCTAssertEqual(first, 1)
        // The player was deleted on purpose: the same link does not bring him back
        store.players = []
        let again = await TeamRosterSync.run(snapshot(["Piet"]), store: store, in: defaults)
        XCTAssertEqual(again, 0)
        XCTAssertTrue(store.players.isEmpty)
        // Another team link runs again
        let other = await TeamRosterSync.run(snapshot(["Piet"], link: "https://sbn.toernooi.nl/team/2"), store: store, in: defaults)
        XCTAssertEqual(other, 1)
    }

    @MainActor
    func testAnotherTeamLinkTakesTheMarkOffThePreviousTeamButNotOffAHandMark() async {
        let defaults = defaults()
        let store = MemoryStore()
        await TeamRosterSync.run(snapshot(["Test Een", "Gedeeld"]), store: store, in: defaults)
        // A player marked by hand stays in the team
        let own = PlayerProfile(name: "Invaller")
        store.players.append(own)
        TeamRoster.replace(TeamRoster.ids(in: defaults) + [own.id], in: defaults)
        await TeamRosterSync.run(snapshot(["Gedeeld", "Nieuw"], link: "https://sbn.toernooi.nl/team/2"), store: store, in: defaults)
        var names: [String] = []
        for id in TeamRoster.ids(in: defaults) {
            for player in store.players where player.id == id { names.append(player.name) }
        }
        XCTAssertEqual(Set(names), Set(["Gedeeld", "Invaller", "Nieuw"]))
        XCTAssertEqual(store.players.count, 4, "the previous team's players stay in Spelers")
    }

    @MainActor
    func testAnInstallThatSwitchedBeforeTheFixIsRepairedOnce() async {
        let defaults = defaults()
        let old = PlayerProfile(name: "Testspeler")
        let current = PlayerProfile(name: "Echte Speler")
        let store = MemoryStore([old, current])
        // As an older version left it: synced for team 2, the marks of team 1 still there, no synced ids
        TeamRoster.replace([old.id, current.id], in: defaults)
        defaults.set("https://sbn.toernooi.nl/team/2", forKey: TeamRosterSync.syncedKey)
        let added = await TeamRosterSync.run(snapshot(["Echte Speler"], link: "https://sbn.toernooi.nl/team/2"), store: store, in: defaults)
        XCTAssertEqual(added, 0)
        XCTAssertEqual(TeamRoster.ids(in: defaults), [current.id])
        XCTAssertEqual(store.players.count, 2)
        // Only once: a hand mark afterwards stays
        TeamRoster.replace([current.id, old.id], in: defaults)
        await TeamRosterSync.run(snapshot(["Echte Speler"], link: "https://sbn.toernooi.nl/team/2"), store: store, in: defaults)
        XCTAssertEqual(TeamRoster.ids(in: defaults), [current.id, old.id])
    }
}
