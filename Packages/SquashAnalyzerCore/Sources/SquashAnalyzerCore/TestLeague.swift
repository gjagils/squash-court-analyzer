import Foundation

// The test competition (Gerd-Jan, 3 December 2026): two made-up teams, Test Thuis
// and Test Uit, with a match every evening at 20:00, so a tester can walk through a
// whole team evening on two own phones on any day. It lives in the app only: the
// club search shows it to testers (`Features.testerTools`), and fetching the team
// never goes to SBN. The servers treat it like any other team, which keeps it apart:
// a team match, its notifications and the lock screen reach only accounts of these
// two teams. The account server lets an account switch to it at any time
// (server/account-worker, TEST_LEAGUE).

public enum TestLeague {
    /// A fixed, made-up competition (a real UUID: the validation of team keys and
    /// fixtures asks for one)
    public static let leagueID = "7E57C0DE-0000-4000-8000-000000000001"
    public static let clubID = "990001"
    public static let competition = "Testcompetitie"
    public static let homeName = "Test Thuis"
    public static let awayName = "Test Uit"
    /// The start of every match, hours after midnight (local time on both phones)
    static let startHour = 20.0
    /// Matches from two days back (no score, so Mijn team keeps refreshing) to two weeks ahead
    static let daysBack = 2
    static let daysAhead = 14

    public static var club: LeagueClub {
        LeagueClub(id: clubID, name: L10n.text("Testcompetitie (alleen voor testers)"), place: "Squash Analyzer")
    }

    public static var homeLink: LeagueTeamLink { link("1") }
    public static var awayLink: LeagueTeamLink { link("2") }

    static func link(_ team: String) -> LeagueTeamLink {
        try! LeagueTeamLink("https://sbn.toernooi.nl/league/\(leagueID)/team/\(team)")
    }

    public static func contains(_ link: LeagueTeamLink) -> Bool {
        link.leagueID == leagueID
    }

    /// The club search shows the test competition to testers who look for it
    public static func matches(search query: String) -> Bool {
        Features.shared.testerTools && query.lowercased().contains("test")
    }

    public static var teams: [LeagueClubTeam] {
        let division = L10n.text("Alleen voor testers")
        return [LeagueClubTeam(name: homeName, division: division, link: homeLink),
                LeagueClubTeam(name: awayName, division: division, link: awayLink)]
    }

    /// The made-up team page: the same programme for both teams, a player list each
    public static func snapshot(for link: LeagueTeamLink, now: Date = Date(),
                                calendar: Calendar = Calendar.current) -> LeagueTeamSnapshot? {
        guard contains(link), link.teamID == "1" || link.teamID == "2" else { return nil }
        let isHome = link.teamID == "1"
        return LeagueTeamSnapshot(source: link.url, name: isHome ? homeName : awayName, competition: competition,
                                  division: L10n.text("Alleen voor testers"), rank: isHome ? 1 : 2, played: 0, points: 0,
                                  fixtures: fixtures(now: now, calendar: calendar),
                                  players: isHome ? players(["Anna", "Bram", "Chris", "Daan"], team: "Thuis", from: 1)
                                                  : players(["Eva", "Femke", "Gijs", "Hugo"], team: "Uit", from: 11),
                                  standings: [standing(homeLink, rank: 1, name: homeName),
                                              standing(awayLink, rank: 2, name: awayName)],
                                  updatedAt: now)
    }

    /// One match a day at 20:00, Test Thuis at home; the day is in its number
    /// (team-match/20261203), so every evening is a new match for both phones
    static func fixtures(now: Date, calendar: Calendar) -> [LeagueFixture] {
        let today = calendar.startOfDay(for: now)
        var result: [LeagueFixture] = []
        for offset in -daysBack...daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)
            let number = (parts.year ?? 0) * 10000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
            let path = "/league/\(leagueID)/team-match/\(number)"
            result.append(LeagueFixture(id: path, date: day.addingTimeInterval(startHour * 3600.0), home: homeName,
                                        away: awayName, score: nil, url: URL(string: "https://sbn.toernooi.nl" + path)!))
        }
        return result
    }

    static func players(_ names: [String], team: String, from first: Int) -> [LeaguePlayer] {
        var result: [LeaguePlayer] = []
        for index in 0..<names.count {
            result.append(LeaguePlayer(id: "/league/\(leagueID)/player/\(first + index)", name: names[index] + " " + team,
                                       record: ""))
        }
        return result
    }

    static func standing(_ link: LeagueTeamLink, rank: Int, name: String) -> LeagueStanding {
        LeagueStanding(id: link.url.path, rank: rank, name: name, played: 0, won: 0, lost: 0, points: 0)
    }
}

/// "Doe alsof het wedstrijdavond is" (Gerd-Jan, 3 December 2026): for testers the
/// team match of the evening can be tried at any hour. The app then reckons as if
/// the chosen match starts in half an hour, for making and joining the team match
/// of the evening and putting two pages together; everything else keeps the real
/// time. It stops by itself after a few hours, and never runs without tester tools.
public enum TesterClock {
    static let offsetKey = "testerClockOffset"
    static let setAtKey = "testerClockSetAt"
    /// How long the pretended time holds (real time)
    static let lasts = 4.0 * 3600.0
    /// The match starts this long after pressing the button
    public static let lead = 30.0 * 60.0

    /// The time the team-evening logic uses
    public static func now(defaults: UserDefaults = UserDefaults.standard, real: Date = Date()) -> Date {
        guard let offset = activeOffset(defaults: defaults, real: real) else { return real }
        return real.addingTimeInterval(offset)
    }

    public static func isActive(defaults: UserDefaults = UserDefaults.standard, real: Date = Date()) -> Bool {
        activeOffset(defaults: defaults, real: real) != nil
    }

    static func activeOffset(defaults: UserDefaults, real: Date) -> Double? {
        guard Features.shared.testerTools, defaults.object(forKey: offsetKey) != nil else { return nil }
        let setAt = defaults.double(forKey: setAtKey)
        guard real.timeIntervalSince1970 - setAt < lasts, real.timeIntervalSince1970 >= setAt else { return nil }
        return defaults.double(forKey: offsetKey)
    }

    /// From now on the match at `start` is half an hour away
    public static func pretend(start: Date, defaults: UserDefaults = UserDefaults.standard, real: Date = Date()) {
        defaults.set(start.timeIntervalSince(real) - lead, forKey: offsetKey)
        defaults.set(real.timeIntervalSince1970, forKey: setAtKey)
    }

    public static func reset(defaults: UserDefaults = UserDefaults.standard) {
        defaults.removeObject(forKey: offsetKey)
        defaults.removeObject(forKey: setAtKey)
    }

    /// The match to pretend with: the next one of the programme without a score
    /// (today's when it has not started), by the real time
    public static func nextFixture(in fixtures: [LeagueFixture], real: Date = Date()) -> LeagueFixture? {
        fixtures.first { fixture in fixture.score == nil && fixture.date > real }
    }
}

/// The tester tools by hand (Gerd-Jan, 18 December 2026): Android cannot tell a
/// Play test build from the store build, so tapping the version line in Over de
/// app seven times turns the tester tools on for this phone (and seven times off
/// again). Debug and TestFlight builds have them anyway (`builtIn`). They only act
/// on this phone or in the closed-off test competition, so a curious user who
/// finds the taps breaks nothing.
@MainActor
public enum TesterUnlock {
    static let key = "testerToolsUnlocked"
    /// Taps in a row it takes
    public static let taps = 7
    /// The longest pause between two taps of one row
    static let pause = 1.5
    /// Debug or TestFlight: on whatever the taps say
    public static var builtIn = false
    static var count = 0
    static var lastTap = 0.0

    public static func isUnlocked(defaults: UserDefaults = UserDefaults.standard) -> Bool {
        defaults.bool(forKey: key)
    }

    /// Sets `Features.testerTools` from the build and the taps (at start-up and after a row)
    public static func apply(defaults: UserDefaults = UserDefaults.standard) {
        Features.shared.testerTools = builtIn || isUnlocked(defaults: defaults)
    }

    /// One tap on the version line. After the seventh in a row the tester tools
    /// switch; the answer is whether they are on now, nil while counting.
    public static func tap(defaults: UserDefaults = UserDefaults.standard, now: Date = Date()) -> Bool? {
        let time = now.timeIntervalSince1970
        count = time - lastTap <= pause ? count + 1 : 1
        lastTap = time
        guard count >= taps else { return nil }
        count = 0
        let on = !isUnlocked(defaults: defaults)
        defaults.set(on, forKey: key)
        if !on { TesterClock.reset(defaults: defaults) }
        apply(defaults: defaults)
        return Features.shared.testerTools
    }
}
