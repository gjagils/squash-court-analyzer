import Foundation

// 4.0, behind Features.shared.playerAccount (docs/voorstel-teamwedstrijd-vinden-4.0.md,
// Gerd-Jan, 6 November 2026): a team match from the programme of Mijn team is
// visible to teammates with an account, and to the opponent, without an
// invitation. It is a live team match on the live Worker that stays off the
// club screen (`clubScreen: false`) until Live delen; the account Worker keeps
// a pointer to it per team and SBN match (`team_lives`). Teammates get the
// invitation key, the opponent a key for the partijen it referees.

/// Where the account side of finding comes from: the account Worker, a fresh
/// token and the team of the account. `PlayerAccount.teamFindingContext()`
/// makes one when the switch is on and the account has a team.
public struct TeamFindingContext: Sendable {
    public let client: AccountClient
    public let token: String
    /// "<league UUID>/<team number>" (`LeagueTeamLink.accountKey`)
    public let teamKey: String

    public init(client: AccountClient, token: String, teamKey: String) {
        self.client = client
        self.token = token
        self.teamKey = teamKey
    }
}

public enum TeamFindingError: Error, Equatable {
    /// The live team match is gone (or its key no longer works)
    case gone
    /// This phone has the match already, on another live team match
    case sharedElsewhere
    /// The opponent's entry has no referee key (another league)
    case noKey
}

/// What `TeamFinding.joinOwn` did: the team matches joined by itself, and the
/// offers that still need Meedoen (the opponent's only)
public struct TeamAutoJoin: Sendable {
    public let joined: [TeamMatch]
    public let offers: [TeamLiveListing]

    public init(joined: [TeamMatch], offers: [TeamLiveListing]) {
        self.joined = joined
        self.offers = offers
    }
}

/// What making a team match visible did
public enum TeamFindingOutcome: Equatable, Sendable {
    /// Our live team match, registered for the team
    case started
    /// A teammate had it already: this phone joined theirs (the starter's name)
    case joined(String)
}

/// A team match that moved to the opponent's page, and the page it left (no tuple: Skip)
public struct TeamMerge: Sendable {
    public let match: TeamMatch
    public let previousLiveId: String
}

/// The team match after making it visible, and how (no tuple: Skip)
public struct TeamFindingResult: Sendable {
    public let match: TeamMatch
    public let outcome: TeamFindingOutcome
}

@MainActor
public enum TeamFinding {
    /// Standard SBN refereeing: the home team referees match 1 and 3 of the
    /// evening (E4 and E1), the away team match 2 and 4 (E2 and E3). The
    /// opponent of the team that keeps the live team match referees these.
    public static func opponentRefereeSlots(keepingSide: TeamSide) -> [Int] {
        keepingSide == TeamSide.home ? [2, 3] : [1, 4]
    }

    /// The SBN match link with the league in capitals, as the account Worker
    /// keeps it ("/league/<UUID>/team-match/<n>"); nil for anything else
    public static func normalizedFixture(_ fixture: String?) -> String? {
        guard let fixture, TeamLiveListing.isFixture(fixture) else { return nil }
        let parts = fixture.components(separatedBy: "/")
        guard parts.count == 5, parts[1] == "league", parts[3] == "team-match", parts[2].count == 36,
              !parts[4].isEmpty else { return nil }
        return "/league/" + parts[2].uppercased() + "/team-match/" + parts[4]
    }

    /// The league of a team key or fixture, in capitals
    static func league(of text: String) -> String {
        for part in text.components(separatedBy: "/") where part.count == 36 { return part.uppercased() }
        return ""
    }

    /// Whether this team match can be visible for the team: from the programme
    /// of the account's team (same league)
    public static func canShare(_ match: TeamMatch, context: TeamFindingContext) -> Bool {
        guard let fixture = normalizedFixture(match.fixtureId) else { return false }
        return league(of: fixture) == league(of: context.teamKey) && !league(of: fixture).isEmpty
    }

    static func sameFixture(_ a: String?, _ b: String?) -> Bool {
        guard let left = normalizedFixture(a), let right = normalizedFixture(b) else { return false }
        return left == right
    }

    // MARK: Making it visible

    /// A new team match from the programme becomes visible for the team: a
    /// teammate's live team match for it is joined, otherwise one is made
    /// (off the club screen, with a key for the opponent) and registered.
    /// Throws when nothing could be made; the match is then unchanged.
    public static func makeVisible(_ match: TeamMatch, context: TeamFindingContext, store: any TeamMatchStore,
                                   live: TeamLive? = nil) async throws -> TeamFindingResult {
        let live = live ?? TeamLive.shared
        guard canShare(match, context: context), let fixture = normalizedFixture(match.fixtureId) else {
            throw TeamFindingError.noKey
        }
        // Someone of the team may have made it already
        var replaces: String? = nil
        if let lives = try? await context.client.teamLives(token: context.token, fixtures: []) {
            for listing in lives where listing.own && listing.fixture == fixture {
                if let joined = try? await joinOwn(listing, into: match, store: store, live: live) {
                    return TeamFindingResult(match: joined, outcome: TeamFindingOutcome.joined(listing.starterName))
                }
                // Its live team match is gone: ours replaces it
                replaces = listing.liveId
            }
        }
        let slots = opponentRefereeSlots(keepingSide: match.ownSide)
        let created = try await live.create(match, teamOnly: true, refereeSlots: slots)
        var changed = match
        changed.liveId = created.id
        changed.liveKey = created.writeKey
        changed.liveOwnerKey = created.ownerKey
        changed.liveTeamOnly = true
        changed.liveRefereeKey = created.refereeKey
        changed.refereeSlots = nil
        try await store.save(changed)
        await live.pushAll(changed)
        let registration = TeamLiveRegistration(fixture: fixture, date: Int64(match.date.timeIntervalSince1970 * 1000.0),
                                                teamName: match.ownName, liveId: created.id, writeKey: created.writeKey,
                                                refereeKey: created.refereeKey, replaces: replaces)
        guard let registered = try? await context.client.registerTeamLive(token: context.token, registration) else {
            // Not registered (no connection to the account Worker): the live team
            // match works, teammates join it with the invitation
            return TeamFindingResult(match: changed, outcome: TeamFindingOutcome.started)
        }
        if registered.wasThereFirst {
            // A teammate made it at the same moment: ours goes, theirs is joined
            var plain = changed
            plain.clearLiveState()
            if let joined = try? await joinOwn(registered.listing, into: plain, store: store, live: live) {
                await live.stop(changed)
                return TeamFindingResult(match: joined, outcome: TeamFindingOutcome.joined(registered.listing.starterName))
            }
        }
        return TeamFindingResult(match: changed, outcome: TeamFindingOutcome.started)
    }

    /// Our match takes the teammate's live team match; what was filled in here stays and goes up
    static func joinOwn(_ listing: TeamLiveListing, into match: TeamMatch, store: any TeamMatchStore,
                        live: TeamLive) async throws -> TeamMatch {
        guard let key = listing.writeKey else { throw TeamFindingError.noKey }
        let state: TeamLiveState
        do {
            _ = try await live.verify(id: listing.liveId, key: key)
            state = try await live.fetch(id: listing.liveId)
        } catch {
            throw TeamFindingError.gone
        }
        let joined = match.linked(to: state, invite: TeamInvite(id: listing.liveId, key: key))
        try await store.save(joined)
        await live.pushAll(joined)
        return joined
    }

    // MARK: Finding

    /// The live team matches to offer: the own team's, and the opponent's for
    /// the matches of today and tomorrow in the programme (only with a referee
    /// key). Those this phone already follows are left out.
    public static func offers(context: TeamFindingContext, fixtures: [LeagueFixture], matches: [TeamMatch],
                              now: Date = Date()) async -> [TeamLiveListing] {
        var asked: [String] = []
        for fixture in fixtures where abs(fixture.date.timeIntervalSince(now)) < 36.0 * 3600.0 {
            if let normalized = normalizedFixture(fixture.id), !asked.contains(normalized) { asked.append(normalized) }
        }
        guard let lives = try? await context.client.teamLives(token: context.token, fixtures: asked) else { return [] }
        var result: [TeamLiveListing] = []
        for listing in lives {
            if !listing.own && listing.refereeKey == nil { continue }
            var followed = false
            for match in matches where match.liveId == listing.liveId { followed = true }
            if !followed { result.append(listing) }
        }
        return result
    }

    /// Joins an offer: the own team's with the invitation key, the opponent's
    /// with the referee key (only its refereed partijen go up from here). An
    /// own match for the same SBN match without a live team match takes it;
    /// `fixtures` (the programme) gives it the fixture id this phone uses.
    public static func join(_ listing: TeamLiveListing, ownTeamName: String, fixtures: [LeagueFixture],
                            store: any TeamMatchStore, live: TeamLive? = nil) async throws -> TeamMatch {
        let live = live ?? TeamLive.shared
        guard let key = listing.own ? listing.writeKey : listing.refereeKey else { throw TeamFindingError.noKey }
        let state: TeamLiveState
        var slots: [Int]? = nil
        do {
            let access = try await live.verifyAccess(id: listing.liveId, key: key)
            if !listing.own { slots = access.slots }
            state = try await live.fetch(id: listing.liveId)
        } catch {
            throw TeamFindingError.gone
        }
        let invite = TeamInvite(id: listing.liveId, key: key)
        let keepingSide: TeamSide = TeamMatch.sameTeam(state.team.away, listing.teamName) ? TeamSide.away : TeamSide.home
        var ownSide = listing.own ? keepingSide : keepingSide.other
        if TeamMatch.sameTeam(state.team.home, ownTeamName) { ownSide = TeamSide.home }
        if TeamMatch.sameTeam(state.team.away, ownTeamName) { ownSide = TeamSide.away }
        var fixtureId = listing.fixture
        for fixture in fixtures where sameFixture(fixture.id, listing.fixture) { fixtureId = fixture.id }

        let all = try await store.loadAll()
        // Joined before: that copy, with what the page has now
        for var existing in all where existing.liveId == listing.liveId {
            _ = existing.mergeLive(state)
            try await store.save(existing)
            return existing
        }
        for existing in all where sameFixture(existing.fixtureId, listing.fixture) {
            if existing.isLive { throw TeamFindingError.sharedElsewhere }
            var linked = existing.linked(to: state, invite: invite)
            linked.refereeSlots = slots
            try await store.save(linked)
            await live.pushAll(linked)
            return linked
        }
        var match = TeamMatch.joining(state, invite: invite, ownSide: ownSide)
        match.fixtureId = fixtureId
        match.refereeSlots = slots
        try await store.save(match)
        return match
    }

    // MARK: Joining by itself (Gerd-Jan, 21 November 2026)

    /// The live team matches this phone joined by itself before, newest last
    static let autoJoinedKey = "teamAutoJoined"

    public static func autoJoined(in defaults: UserDefaults = UserDefaults.standard) -> [String] {
        // One string, ids (letters and digits) with a space between: Skip has no stringArray
        var ids: [String] = []
        for id in (defaults.string(forKey: autoJoinedKey) ?? "").components(separatedBy: " ") where !id.isEmpty { ids.append(id) }
        return ids
    }

    /// This live team match is never joined by itself (again): it was joined
    /// by itself, or the team match was deleted on this phone (also one this
    /// phone started or joined with Meedoen)
    public static func noteJoined(_ liveId: String, in defaults: UserDefaults = UserDefaults.standard) {
        var tried = autoJoined(in: defaults)
        if tried.contains(liveId) { return }
        tried.append(liveId)
        while tried.count > 40 { tried.remove(at: 0) }
        defaults.set(tried.joined(separator: " "), forKey: autoJoinedKey)
    }

    /// "Iedereen doet vanzelf mee": the own team's live team matches among
    /// `offers` are joined without asking, once each, and never offered with
    /// Meedoen (Gerd-Jan, 21 November 2026: Meedoen no longer applies to
    /// teammates). One that was joined by itself before or deleted on this
    /// phone is left out altogether, so deleting a team match is not undone a
    /// minute later; it can still be joined with the invitation. What comes
    /// back as `offers` is the opponent's (the referee key), which keeps
    /// Meedoen. Without a connection nothing is noted and the next round
    /// tries again.
    public static func joinOwn(_ offers: [TeamLiveListing], ownTeamName: String, fixtures: [LeagueFixture],
                               store: any TeamMatchStore, live: TeamLive? = nil,
                               defaults: UserDefaults = UserDefaults.standard) async -> TeamAutoJoin {
        var joined: [TeamMatch] = []
        var left: [TeamLiveListing] = []
        for listing in offers {
            if !listing.own {
                left.append(listing)
                continue
            }
            if autoJoined(in: defaults).contains(listing.liveId) { continue }
            do {
                let match = try await join(listing, ownTeamName: ownTeamName, fixtures: fixtures, store: store, live: live)
                joined.append(match)
            } catch TeamFindingError.gone {
                // Gone, or no connection: tried again next time
                continue
            } catch {
                // Not possible here (the match is live on another page on this phone): not tried again
            }
            noteJoined(listing.liveId, in: defaults)
        }
        if !joined.isEmpty { TeamMatchSupport.noteChange() }
        return TeamAutoJoin(joined: joined, offers: left)
    }

    // MARK: Made by itself on the match day (Gerd-Jan, 27 November 2026)

    /// The SBN matches (normalized fixtures) this phone made a team match for
    /// by itself, had one for, or deleted one of, newest last: never made by
    /// itself (again)
    static let autoStartedKey = "teamAutoStarted"

    /// From how long before the start until how long after it a team match is
    /// made by itself: the evening, with time to arrive and warm up
    public static let autoStartBefore: TimeInterval = 2.0 * 3600.0
    public static let autoStartAfter: TimeInterval = 3.0 * 3600.0
    /// The away team starts an hour later (4.2, Gerd-Jan, 2 December 2026): the
    /// home team usually has one by then, which the away team joins as the
    /// opponent, so both teams end up on one page
    public static let autoStartBeforeAway: TimeInterval = 1.0 * 3600.0

    public static func autoStarted(in defaults: UserDefaults = UserDefaults.standard) -> [String] {
        var fixtures: [String] = []
        for fixture in (defaults.string(forKey: autoStartedKey) ?? "").components(separatedBy: " ") where !fixture.isEmpty {
            fixtures.append(fixture)
        }
        return fixtures
    }

    /// This SBN match never gets a team match by itself (again)
    public static func noteStarted(_ fixtureId: String?, in defaults: UserDefaults = UserDefaults.standard) {
        guard let fixture = normalizedFixture(fixtureId) else { return }
        var noted = autoStarted(in: defaults)
        if noted.contains(fixture) { return }
        noted.append(fixture)
        while noted.count > 40 { noted.remove(at: 0) }
        defaults.set(noted.joined(separator: " "), forKey: autoStartedKey)
    }

    /// For testers (Instellingen, only with `Features.testerTools`): every SBN
    /// match may get a team match by itself again
    public static func clearAutoStarted(in defaults: UserDefaults = UserDefaults.standard) {
        defaults.removeObject(forKey: autoStartedKey)
    }

    /// The match of the programme that gets a team match by itself now: in the
    /// own league, no result yet, from `autoStartBefore` before its start to
    /// `autoStartAfter` after it, not noted before and without a team match
    /// on this phone. A match that has one is noted, so deleting that team
    /// match later is not undone.
    static func autoStartFixture(fixtures: [LeagueFixture], matches: [TeamMatch], context: TeamFindingContext,
                                 ownTeamName: String, defaults: UserDefaults, now: Date) -> LeagueFixture? {
        let noted = autoStarted(in: defaults)
        for fixture in fixtures {
            guard let normalized = normalizedFixture(fixture.id), fixture.score == nil,
                  league(of: normalized) == league(of: context.teamKey) else { continue }
            let fromStart = now.timeIntervalSince(fixture.date)
            let before = TeamMatch.sameTeam(fixture.away, ownTeamName) ? autoStartBeforeAway : autoStartBefore
            if fromStart < -before || fromStart > autoStartAfter { continue }
            if noted.contains(normalized) { continue }
            if CompetitionOverview.match(for: fixture, in: matches, among: fixtures) != nil {
                noteStarted(fixture.id, in: defaults)
                continue
            }
            return fixture
        }
        return nil
    }

    /// "De teamwedstrijd van vandaag staat vanzelf klaar": on the evening of a
    /// match of the programme the first phone of the team with an account
    /// joins the opponent's team match for it when there is one (4.2), else
    /// makes the team match (`makeVisible`, for the team only) when no
    /// teammate has one; a teammate's is joined instead, and two phones at
    /// the same moment end up on one (`wasThereFirst`). The other phones join
    /// it by themselves (`joinOwn`). Once per SBN match: deleted here, it is
    /// not made again. Nil when nothing was made or joined; without a
    /// connection nothing is noted and the next round tries again.
    public static func startToday(context: TeamFindingContext, fixtures: [LeagueFixture], ownTeamName: String,
                                  store: any TeamMatchStore, live: TeamLive? = nil,
                                  defaults: UserDefaults = UserDefaults.standard, now: Date = Date()) async -> TeamFindingResult? {
        guard let all = try? await store.loadAll(),
              let fixture = autoStartFixture(fixtures: fixtures, matches: all, context: context, ownTeamName: ownTeamName,
                                             defaults: defaults, now: now)
        else { return nil }
        // One page for both teams (4.2, Gerd-Jan, 2 December 2026): when the
        // opponent keeps this match already and our team has none, ours joins
        // theirs with the referee key, so the partijen each team referees and
        // the stand reach both teams. Our own team's page still goes first.
        if let normalized = normalizedFixture(fixture.id),
           let lives = try? await context.client.teamLives(token: context.token, fixtures: [normalized]) {
            var ownExists = false
            for listing in lives where listing.own && listing.fixture == normalized { ownExists = true }
            if !ownExists {
                for listing in lives where !listing.own && listing.fixture == normalized && listing.refereeKey != nil {
                    guard let joined = try? await join(listing, ownTeamName: ownTeamName, fixtures: fixtures, store: store,
                                                       live: live) else { continue }
                    noteStarted(fixture.id, in: defaults)
                    noteJoined(listing.liveId, in: defaults)
                    TeamMatchSupport.noteChange()
                    return TeamFindingResult(match: joined, outcome: TeamFindingOutcome.joined(listing.starterName))
                }
            }
        }
        let match = TeamMatch.from(fixture: fixture, ownTeam: ownTeamName)
        guard let result = try? await makeVisible(match, context: context, store: store, live: live) else { return nil }
        noteStarted(fixture.id, in: defaults)
        if let liveId = result.match.liveId { noteJoined(liveId, in: defaults) }
        TeamMatchSupport.noteChange()
        return result
    }

    // MARK: Two pages become one (4.2, Gerd-Jan, 2 December 2026)

    /// "Aanmelden achteraf" (Gerd-Jan, 3 December 2026): a live team match this
    /// phone started before its account was complete (or without a connection to
    /// the account server) was never registered, so neither the team nor the
    /// opponent found it. Once the account has a team, such a page of a match of
    /// today or tomorrow is registered after all. When a teammate's page is there
    /// already, this phone joins that one and stops its own. A partij being
    /// scored waits for the next round. Returns the matches that joined a
    /// teammate's page (the lock screen follows them).
    public static func registerLeftovers(context: TeamFindingContext, fixtures: [LeagueFixture], store: any TeamMatchStore,
                                         live: TeamLive? = nil, defaults: UserDefaults = UserDefaults.standard,
                                         now: Date = Date()) async -> [TeamFindingResult] {
        let live = live ?? TeamLive.shared
        guard let all = try? await store.loadAll() else { return [] }
        var candidates: [TeamMatch] = []
        var asked: [String] = []
        for match in all where match.isLiveOwner && !match.isOpponentCopy && canShare(match, context: context) {
            guard let normalized = normalizedFixture(match.fixtureId) else { continue }
            var soon = false
            for fixture in fixtures where sameFixture(fixture.id, match.fixtureId) && fixture.score == nil
                && abs(fixture.date.timeIntervalSince(now)) < 36.0 * 3600.0 {
                soon = true
            }
            if !soon { continue }
            candidates.append(match)
            if !asked.contains(normalized) { asked.append(normalized) }
        }
        guard !candidates.isEmpty,
              let lives = try? await context.client.teamLives(token: context.token, fixtures: asked) else { return [] }
        var joined: [TeamFindingResult] = []
        for match in candidates {
            guard let normalized = normalizedFixture(match.fixtureId), let liveId = match.liveId,
                  let writeKey = match.liveKey else { continue }
            var registered = false
            var teammate: TeamLiveListing? = nil
            for listing in lives where listing.own && listing.fixture == normalized {
                if listing.liveId == liveId { registered = true } else { teammate = listing }
            }
            if registered { continue }
            var scoring = false
            for partij in match.partijen where partij.trackingMatchId != nil && !partij.isOver { scoring = true }
            if scoring { continue }
            var replaces: String? = nil
            if let teammate {
                if let result = await joinInstead(match, listing: teammate, store: store, live: live) {
                    noteStarted(match.fixtureId, in: defaults)
                    joined.append(result)
                    continue
                }
                // The teammate's live team match is gone: ours replaces it
                replaces = teammate.liveId
            }
            let registration = TeamLiveRegistration(fixture: normalized, date: Int64(match.date.timeIntervalSince1970 * 1000.0),
                                                    teamName: match.ownName, liveId: liveId, writeKey: writeKey,
                                                    refereeKey: match.liveRefereeKey, replaces: replaces)
            guard let answer = try? await context.client.registerTeamLive(token: context.token, registration) else { continue }
            noteStarted(match.fixtureId, in: defaults)
            if answer.wasThereFirst, let result = await joinInstead(match, listing: answer.listing, store: store, live: live) {
                joined.append(result)
            }
        }
        if !joined.isEmpty { TeamMatchSupport.noteChange() }
        return joined
    }

    /// Our page goes, the teammate's is joined with what we filled in
    static func joinInstead(_ match: TeamMatch, listing: TeamLiveListing, store: any TeamMatchStore,
                            live: TeamLive) async -> TeamFindingResult? {
        var plain = match
        plain.clearLiveState()
        guard let result = try? await joinOwn(listing, into: plain, store: store, live: live) else { return nil }
        await live.stop(match)
        return TeamFindingResult(match: result, outcome: TeamFindingOutcome.joined(listing.starterName))
    }

    /// Both teams kept a page for the same SBN match (started at the same
    /// moment, one made by hand, or an older app on the other side): the home
    /// team's page stays and the away team's phones move to it, with the
    /// referee key. What this phone filled in goes up where that page has
    /// nothing yet; the own team's registration goes, so teammates follow on
    /// their next round. A match with a partij being scored right now waits
    /// for the next round, so the scorer keeps reaching its page. The away
    /// team's own page is left to expire on the live Worker.
    public static func mergeWithOpponent(context: TeamFindingContext, fixtures: [LeagueFixture], ownTeamName: String,
                                         store: any TeamMatchStore, live: TeamLive? = nil,
                                         defaults: UserDefaults = UserDefaults.standard, now: Date = Date()) async -> [TeamMerge] {
        let live = live ?? TeamLive.shared
        guard let all = try? await store.loadAll() else { return [] }
        var candidates: [TeamMatch] = []
        var asked: [String] = []
        for match in all where match.isLive && !match.isOpponentCopy {
            guard let normalized = normalizedFixture(match.fixtureId) else { continue }
            var away = false
            for fixture in fixtures where sameFixture(fixture.id, match.fixtureId) && fixture.score == nil
                && abs(fixture.date.timeIntervalSince(now)) < 36.0 * 3600.0
                && TeamMatch.sameTeam(fixture.away, ownTeamName) && !TeamMatch.sameTeam(fixture.home, ownTeamName) {
                away = true
            }
            if !away { continue }
            var scoring = false
            for partij in match.partijen where partij.trackingMatchId != nil && !partij.isOver { scoring = true }
            if scoring { continue }
            candidates.append(match)
            if !asked.contains(normalized) { asked.append(normalized) }
        }
        guard !candidates.isEmpty,
              let lives = try? await context.client.teamLives(token: context.token, fixtures: asked) else { return [] }
        var merged: [TeamMerge] = []
        for match in candidates {
            guard let normalized = normalizedFixture(match.fixtureId), let previous = match.liveId else { continue }
            for listing in lives where !listing.own && listing.fixture == normalized && listing.refereeKey != nil
                && listing.liveId != previous {
                guard let moved = try? await moveToOpponent(match, listing: listing, context: context, store: store, live: live)
                else { continue }
                noteStarted(match.fixtureId, in: defaults)
                noteJoined(listing.liveId, in: defaults)
                merged.append(TeamMerge(match: moved, previousLiveId: previous))
                break
            }
        }
        if !merged.isEmpty { TeamMatchSupport.noteChange() }
        return merged
    }

    /// Our team match takes the opponent's page with its referee key; what
    /// was filled in here stays on this phone and goes up to empty partijen
    static func moveToOpponent(_ match: TeamMatch, listing: TeamLiveListing, context: TeamFindingContext,
                               store: any TeamMatchStore, live: TeamLive) async throws -> TeamMatch {
        guard let key = listing.refereeKey else { throw TeamFindingError.noKey }
        let access: TeamLiveAccess
        let state: TeamLiveState
        do {
            access = try await live.verifyAccess(id: listing.liveId, key: key)
            state = try await live.fetch(id: listing.liveId)
        } catch {
            throw TeamFindingError.gone
        }
        var plain = match
        plain.clearLiveState()
        var moved = plain.linked(to: state, invite: TeamInvite(id: listing.liveId, key: key))
        moved.refereeSlots = access.slots
        try await store.save(moved)
        for partij in moved.partijen where partij.hasEntry && partij.fromLive != true && state.partijen[String(partij.slot)] == nil {
            _ = await live.push(partij, in: moved)
        }
        await forget(match, context: context)
        return moved
    }

    // MARK: At the start of a match (Gerd-Jan, 21 November 2026)

    /// A team match from the programme that a match was just started for
    /// becomes visible for the team (`makeVisible`: a teammate's live team
    /// match for it is joined, else ours is made and registered), so two
    /// teammates who each start a partij end up on one page without anyone
    /// making a team match first. Read from the store, so the partij that is
    /// being tracked stays. Nil when nothing changed: no account or team, not
    /// a match of the programme, live already, or no connection.
    public static func shareAtStart(teamMatchId: UUID, store: any TeamMatchStore, context: TeamFindingContext? = nil,
                                    live: TeamLive? = nil) async -> TeamMatch? {
        guard let all = try? await store.loadAll() else { return nil }
        var stored: TeamMatch? = nil
        for match in all where match.id == teamMatchId { stored = match }
        guard let stored, !stored.isLive else { return nil }
        let account: TeamFindingContext?
        if let context {
            account = context
        } else {
            account = await PlayerAccount.shared.teamFindingContext()
        }
        guard let account, canShare(stored, context: account) else { return nil }
        guard let result = try? await makeVisible(stored, context: account, store: store, live: live) else { return nil }
        TeamMatchSupport.noteChange()
        return result.match
    }

    // MARK: After a match (Gerd-Jan, 13 November 2026)

    /// The team match to ask about after a coach or referee match ("hoort
    /// deze wedstrijd erbij?"): the one of today on this phone
    /// (`TeamMatchSupport.candidate`), and with an account a teammate's live
    /// team match of today that this phone has not joined yet. That one comes
    /// back as it would be after joining, not saved:
    /// `TeamMatchSupport.linkOnMatchDay` stores it once a partij is chosen, so
    /// "Nee, gewone wedstrijd" joins nothing. Without an account, a
    /// connection or a find it is the local answer.
    public static func matchDayCandidate(store: any TeamMatchStore, context: TeamFindingContext? = nil,
                                         live: TeamLive? = nil, now: Date = Date()) async -> TeamMatch? {
        let local = await TeamMatchSupport.candidate(store: store, now: now)
        if let local, local.isLive { return local }
        let account: TeamFindingContext?
        if let context {
            account = context
        } else {
            account = await PlayerAccount.shared.teamFindingContext()
        }
        guard let account, let lives = try? await account.client.teamLives(token: account.token, fixtures: []) else { return local }
        let live = live ?? TeamLive.shared
        let all = (try? await store.loadAll()) ?? []
        let team = TeamMatchSupport.cachedTeam()
        let calendar = Calendar.current
        for listing in lives where listing.own {
            guard let key = listing.writeKey,
                  calendar.isDate(Date(timeIntervalSince1970: Double(listing.matchAt) / 1000.0), inSameDayAs: now) else { continue }
            if let local {
                // The match of today on this phone is another one: that one is asked about
                if !sameFixture(local.fixtureId, listing.fixture) { continue }
            } else {
                // Joined before or decided here: not asked about again
                var known = false
                for match in all where match.liveId == listing.liveId || sameFixture(match.fixtureId, listing.fixture) { known = true }
                if known { continue }
            }
            let state: TeamLiveState
            do {
                _ = try await live.verify(id: listing.liveId, key: key)
                state = try await live.fetch(id: listing.liveId)
            } catch {
                continue
            }
            let invite = TeamInvite(id: listing.liveId, key: key)
            var found: TeamMatch
            if let local {
                found = local.linked(to: state, invite: invite)
            } else {
                var ownSide: TeamSide = TeamMatch.sameTeam(state.team.away, listing.teamName) ? TeamSide.away : TeamSide.home
                if let team {
                    if TeamMatch.sameTeam(state.team.home, team.name) { ownSide = TeamSide.home }
                    if TeamMatch.sameTeam(state.team.away, team.name) { ownSide = TeamSide.away }
                }
                found = TeamMatch.joining(state, invite: invite, ownSide: ownSide)
                found.fixtureId = listing.fixture
                if let team {
                    for fixture in team.fixtures where sameFixture(fixture.id, listing.fixture) { found.fixtureId = fixture.id }
                }
            }
            if found.isComplete { continue }
            return found
        }
        return local
    }

    // MARK: Ending

    /// The team match leaves the list of the team (stopped or deleted here):
    /// only the own registration goes; best effort. Asked for every live team
    /// match of the own team, not only on the phone that holds the owner key
    /// (Gerd-Jan, 21 November 2026: after a reinstall the starter's own team
    /// match came back as an offer with Meedoen and deleting it changed
    /// nothing): the account Worker only removes a registration the signed-in
    /// player made, so a teammate's stays.
    public static func forget(_ match: TeamMatch, context: TeamFindingContext) async {
        guard match.isLive, !match.isOpponentCopy, let fixture = normalizedFixture(match.fixtureId) else { return }
        try? await context.client.removeTeamLive(token: context.token, fixture: fixture)
    }

    /// The partijen the opponent referees now (the owner's referee key), or nil when unknown
    public static func currentRefereeSlots(_ match: TeamMatch, live: TeamLive? = nil) async -> [Int]? {
        let live = live ?? TeamLive.shared
        guard let id = match.liveId, let key = match.liveRefereeKey,
              let access = try? await live.verifyAccess(id: id, key: key) else { return nil }
        return access.slots
    }
}
