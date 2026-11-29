-- Security check of 29 November 2026 (docs/beveiligingscontrole.md, point 2):
-- the team key is not verified, so one account could hop from team to team
-- and collect every team's live write key. When the team key last changed;
-- a next change waits a day. NULL: never changed since the account was made.
ALTER TABLE players ADD COLUMN team_changed_at INTEGER;
