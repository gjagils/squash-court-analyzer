import Foundation

/// Which players are in your own team ("In mijn team" in Spelers). A list of
/// player ids in the settings, not a column on the player: no SwiftData or
/// Room migration, and it travels in the backup (`TeamBackup`). The selection
/// buttons of a team match offer these players first.
public enum TeamRoster {
    public static let storageKey = "teamPlayerIds"

    /// The ids in a stored value ("id1,id2"), without empties and duplicates
    public static func parse(_ raw: String) -> [String] {
        var ids: [String] = []
        for part in raw.components(separatedBy: ",") {
            let id = part.trimmingCharacters(in: .whitespaces)
            if !id.isEmpty && !ids.contains(id) { ids.append(id) }
        }
        return ids
    }

    public static func raw(_ ids: [String]) -> String { ids.joined(separator: ",") }

    public static func contains(_ id: String, in raw: String) -> Bool { parse(raw).contains(id) }

    /// The stored value with `id` added or removed
    public static func setting(_ id: String, inTeam: Bool, in raw: String) -> String {
        var ids = parse(raw)
        if inTeam {
            if !ids.contains(id) { ids.append(id) }
        } else {
            ids = ids.filter { other in other != id }
        }
        return TeamRoster.raw(ids)
    }

    public static func ids(in defaults: UserDefaults = UserDefaults.standard) -> [String] {
        parse(defaults.string(forKey: TeamRoster.storageKey) ?? "")
    }

    public static func replace(_ ids: [String], in defaults: UserDefaults = UserDefaults.standard) {
        defaults.set(TeamRoster.raw(ids), forKey: TeamRoster.storageKey)
    }
}

/// Team matches and the team flags in the full backup (format 4). Both
/// platforms call this from their backup code: `attach` when a backup is
/// made, `restore` after the rest of the file was restored.
public enum TeamBackup {
    /// The backup with this phone's team matches and team players added
    public static func attach(_ backup: FullBackup, directory: URL) -> FullBackup {
        var result = backup
        // Written also when empty: a restore that replaces everything must be
        // able to tell "this phone has none" from "an older file that does not
        // say". A team file that cannot be read is left out (nil, "does not
        // say"), so this backup never wipes team matches on another phone.
        if var matches = try? TeamMatchFile.load(in: directory) {
            // The live key of an evening is no use after the evening: not in the file
            for index in 0..<matches.count {
                matches[index].clearLiveState()
            }
            result.teamMatches = matches
        }
        result.teamPlayerIds = TeamRoster.ids()
        // The coach's notes per game live in the same folder (GameNotes)
        let notes = GameNoteFile.read(in: directory)
        if !notes.isEmpty { result.gameNotes = GameNoteFile.list(notes) }
        // And which matches are oefenpartijen (PracticeMatches)
        let practice = PracticeMatchFile.read(in: directory)
        if !practice.isEmpty { result.practiceMatchIds = practice }
        // And the players' SquashLevels ids (SquashLevelsLinks)
        let levels = SquashLevelsFile.read(in: directory)
        if !levels.isEmpty { result.squashLevelsLinks = levels }
        return result
    }

    /// Merging adds the matches that are not there yet (the newest edit of a
    /// match wins) and the team players; replacing swaps them for the file's,
    /// but only for what the file has, so an older file wipes nothing.
    /// Throws when the file cannot be written, so the restore does not report
    /// "done" for team matches that were not saved. Returns how many team
    /// matches were added (not the ones that were updated).
    @discardableResult
    public static func restore(_ backup: FullBackup, directory: URL, replacing: Bool) throws -> Int {
        var added = 0
        if let incoming = backup.teamMatches {
            var current: [TeamMatch] = replacing ? [] : try TeamMatchFile.load(in: directory)
            for match in incoming {
                var found = false
                for index in 0..<current.count where current[index].id == match.id {
                    found = true
                    if match.updatedAt > current[index].updatedAt { current[index] = match.normalized() }
                }
                if !found {
                    current.append(match.normalized())
                    added += 1
                }
            }
            try TeamMatchFile.write(current, in: directory)
        }
        if let incoming = backup.gameNotes {
            // Merging keeps a note this phone already has; replacing takes the file's
            var notes: [String: String] = replacing ? [:] : GameNoteFile.read(in: directory)
            for note in incoming where notes[note.gameId] == nil { notes[note.gameId] = note.text }
            try GameNoteFile.write(notes, in: directory)
        }
        if let incoming = backup.practiceMatchIds {
            // Merging adds the file's; replacing takes the file's
            var ids: [String] = replacing ? [] : PracticeMatchFile.read(in: directory)
            ids.append(contentsOf: incoming)
            try PracticeMatchFile.write(ids, in: directory)
            PracticeMatches.shared.reload()
        }
        if let incoming = backup.squashLevelsLinks {
            let links = SquashLevelsFile.merged(incoming, into: SquashLevelsFile.read(in: directory), replacing: replacing)
            try SquashLevelsFile.write(links, in: directory)
            SquashLevelsLinks.shared.reload()
        }
        if let ids = backup.teamPlayerIds {
            var merged: [String] = replacing ? [] : TeamRoster.ids()
            for id in ids where !merged.contains(id) { merged.append(id) }
            TeamRoster.replace(merged)
        }
        return added
    }
}

/// Loads the players of Mijn team (the SBN team page) into Spelers, once per
/// team link, and marks them "In mijn team". A name already in Spelers only
/// gets the mark; nothing else of that player changes. With another team link
/// the players of the previous team lose the mark (they stay in Spelers); a
/// player you marked yourself keeps it.
public enum TeamRosterSync {
    /// The team link (source URL) the players were last loaded for
    public static let syncedKey = "teamRosterSyncedFor"
    /// The ids that sync marked for that link ("id1,id2"), so a new team link
    /// knows which marks to take away. Missing on installs from before 11 December 2026.
    public static let syncedIdsKey = "teamRosterSyncedIds"

    public static func needsSync(_ snapshot: LeagueTeamSnapshot, in defaults: UserDefaults = UserDefaults.standard) -> Bool {
        !snapshot.players.isEmpty && defaults.string(forKey: syncedKey) != snapshot.source.absoluteString
    }

    /// Returns how many new players were made; 0 when it already ran for this link.
    /// A failing store leaves the link unmarked, so the next start tries again.
    @MainActor @discardableResult
    public static func run(_ snapshot: LeagueTeamSnapshot, store: any PlayerProfileStore,
                           in defaults: UserDefaults = UserDefaults.standard) async -> Int {
        guard needsSync(snapshot, in: defaults) else {
            if !snapshot.players.isEmpty && defaults.string(forKey: syncedIdsKey) == nil {
                await repair(snapshot, store: store, in: defaults)
            }
            await linkAccounts(snapshot, store: store, in: defaults)
            return 0
        }
        guard var known = try? await store.loadPlayers() else { return 0 }
        var ids = TeamRoster.ids(in: defaults)
        var teamIds: [String] = []
        var added = 0
        do {
            for incoming in snapshot.players {
                let name = incoming.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if name.isEmpty { continue }
                var matchId: String? = nil
                for player in known where TeamMatch.sameTeam(player.name, name) { matchId = player.id }
                if matchId == nil {
                    let made = PlayerProfile(name: name)
                    try await store.savePlayer(made)
                    known.append(made)
                    matchId = made.id
                    added += 1
                }
                if let matchId, !teamIds.contains(matchId) { teamIds.append(matchId) }
            }
        } catch {
            for id in teamIds where !ids.contains(id) { ids.append(id) }
            TeamRoster.replace(ids, in: defaults)
            return added
        }
        ids = kept(ids, previous: previousIds(in: defaults, roster: ids), team: teamIds)
        for id in teamIds where !ids.contains(id) { ids.append(id) }
        TeamRoster.replace(ids, in: defaults)
        defaults.set(snapshot.source.absoluteString, forKey: syncedKey)
        defaults.set(TeamRoster.raw(teamIds), forKey: syncedIdsKey)
        await linkAccounts(snapshot, store: store, in: defaults)
        return added
    }

    /// The marks sync made for the previous team link. Before the first sync
    /// there are none; an install from before `syncedIdsKey` does not know
    /// them, so every mark counts as one (a mark set by hand is lost once).
    static func previousIds(in defaults: UserDefaults, roster: [String]) -> [String] {
        if defaults.string(forKey: syncedKey) == nil { return [] }
        if let raw = defaults.string(forKey: syncedIdsKey) { return TeamRoster.parse(raw) }
        return roster
    }

    /// The roster without the previous team's marks, except for players also in this team
    static func kept(_ roster: [String], previous: [String], team: [String]) -> [String] {
        var result: [String] = []
        for id in roster {
            var fromPrevious = false
            for other in previous where other.lowercased() == id.lowercased() { fromPrevious = true }
            var inTeam = false
            for other in team where other.lowercased() == id.lowercased() { inTeam = true }
            if !fromPrevious || inTeam { result.append(id) }
        }
        return result
    }

    /// Once, on an install that switched team before `syncedIdsKey` existed:
    /// the marks become the players of the current team, so the players of an
    /// earlier team are no longer "In mijn team". Makes no players.
    @MainActor
    static func repair(_ snapshot: LeagueTeamSnapshot, store: any PlayerProfileStore, in defaults: UserDefaults) async {
        guard let known = try? await store.loadPlayers() else { return }
        var teamIds: [String] = []
        for incoming in snapshot.players {
            let name = incoming.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty { continue }
            for player in known where TeamMatch.sameTeam(player.name, name) && !teamIds.contains(player.id) {
                teamIds.append(player.id)
            }
        }
        let ids = kept(TeamRoster.ids(in: defaults), previous: TeamRoster.ids(in: defaults), team: teamIds)
        TeamRoster.replace(ids, in: defaults)
        defaults.set(TeamRoster.raw(teamIds), forKey: syncedIdsKey)
    }

    /// 4.0: players in Spelers with the name of an SBN team player get linked
    /// to that SBN player, and what teammates' claims taught this phone comes in
    @MainActor
    static func linkAccounts(_ snapshot: LeagueTeamSnapshot, store: any PlayerProfileStore, in defaults: UserDefaults) async {
        guard Features.shared.playerAccount, let known = try? await store.loadPlayers() else { return }
        let linked = PlayerSBNLinks.fill(from: snapshot.players, players: known, in: defaults)
        await PlayerAccount.shared.learnLinks(players: known)
        // New links: their avatars come at once
        if linked > 0 { await AccountSync.shared.syncAvatars(force: true) }
    }
}
