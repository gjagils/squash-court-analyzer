// Live team matches (Competitie): /api/team, the page at /t/:id and the
// TeamSession object. Same style as api.test.js, own limiter counts.
import { SELF, env, runDurableObjectAlarm } from 'cloudflare:test';
import { describe, expect, it } from 'vitest';
import { cleanPartijName, cleanTeamName, validatePartij, validateTeamHeader } from '../src/validate.js';

const BASE = 'https://live.test';
const DAY = Date.UTC(2026, 9, 30, 19, 0, 0);
const header = { home: 'All Inn Squash 8', away: 'Squash Delft 8', date: DAY };
const partij = {
  p1: 'Gerd-Jan van Gils', p2: 'Ronald', bestOf: 5, games: [[11, 8]], score: [3, 2], gamesWon: [1, 0],
  server: 1, side: 'R', status: 'playing',
};

let ipCounter = 0;
const nextIp = () => `10.3.${Math.floor(ipCounter / 250)}.${(ipCounter++ % 250) + 1}`;

async function call(method, path, body, key) {
  const headers = { 'Content-Type': 'application/json', 'CF-Connecting-IP': nextIp() };
  if (key) headers.Authorization = `Bearer ${key}`;
  const res = await SELF.fetch(BASE + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* not json */ }
  return { status: res.status, json, text, headers: res.headers };
}

async function openEvents(id) {
  const res = await SELF.fetch(`${BASE}/api/team/${id}/events`, { headers: { 'CF-Connecting-IP': '10.0.0.2' } });
  const reader = res.body ? res.body.getReader() : null;
  const events = [];
  let buffer = '';
  const decoder = new TextDecoder();
  async function read(count) {
    while (events.length < count) {
      const { done, value } = await reader.read();
      if (done) break;
      buffer += decoder.decode(value, { stream: true });
      let index;
      while ((index = buffer.indexOf('\n\n')) >= 0) {
        const block = buffer.slice(0, index);
        buffer = buffer.slice(index + 2);
        const event = /^event: (.*)$/m.exec(block);
        const data = /^data: (.*)$/m.exec(block);
        if (event && data) events.push({ event: event[1], data: JSON.parse(data[1]) });
      }
    }
    return events;
  }
  return { status: res.status, read, close: () => reader.cancel() };
}

const teamStub = (id) => env.TEAM.get(env.TEAM.idFromName(id));

describe('input', () => {
  it('team names keep letters, digits and a few marks', () => {
    expect(cleanTeamName('  Squash   Delft 8 ', 'x')).toBe('Squash Delft 8');
    expect(cleanTeamName('<b>All Inn</b>', 'x')).toBe('bAll Innb');
    expect(cleanTeamName('', 'fallback')).toBe('fallback');
    expect(cleanTeamName('a'.repeat(80), 'x').length).toBe(40);
  });

  it('a header needs both teams; an odd day becomes now', () => {
    expect(validateTeamHeader({ home: 'A', away: '' })).toBeNull();
    expect(validateTeamHeader('nope')).toBeNull();
    expect(validateTeamHeader(header)).toEqual({ home: 'All Inn Squash 8', away: 'Squash Delft 8', date: DAY });
    const odd = validateTeamHeader({ home: 'A', away: 'B', date: 12 });
    expect(Math.abs(odd.date - Date.now())).toBeLessThan(5000);
    expect(validateTeamHeader({ home: 'A', away: 'B', date: '2026-10-30T19:00:00Z' }).date).toBe(DAY);
    expect(validateTeamHeader({ ...header, clubScreen: false }).clubScreen).toBe(false);
    expect(validateTeamHeader({ ...header, clubScreen: true }).clubScreen).toBeUndefined();
  });

  it('a header may carry the SBN team pages of both teams, nothing else', () => {
    const uuid = '0f1e2d3c-4b5a-6978-8a9b-0c1d2e3f4a5b';
    const both = validateTeamHeader({ ...header, homeTeam: `${uuid}/12`, awayTeam: ` ${uuid.toUpperCase()}/7 ` });
    expect(both.homeTeam).toBe(`${uuid.toUpperCase()}/12`);
    expect(both.awayTeam).toBe(`${uuid.toUpperCase()}/7`);
    const odd = validateTeamHeader({ ...header, homeTeam: 'https://evil.example/x', awayTeam: `${uuid}/12/3` });
    expect(odd.homeTeam).toBeUndefined();
    expect(odd.awayTeam).toBeUndefined();
  });

  it('a partij: first names, or none; scores optional for a hand-filled one', () => {
    expect(cleanPartijName('Gerd-Jan van Gils')).toBe('Gerd-Jan');
    expect(cleanPartijName('')).toBe('');
    expect(cleanPartijName(7)).toBe('');
    const clean = validatePartij({ ...partij, email: 'x@y.z', lastPoint: 'Jan: Winner' });
    expect(clean.p1).toBe('Gerd-Jan');
    expect(clean.email).toBeUndefined();
    expect(clean.lastPoint).toBe('Jan: Winner');
    // Only who won: no games with a score, no names
    const filled = validatePartij({ status: 'finished', gamesWon: [3, 1], winner: 1 });
    expect(filled).toMatchObject({ p1: '', p2: '', bestOf: 5, games: [], score: [0, 0], gamesWon: [3, 1], winner: 1, side: 'R', server: 1 });
    expect(validatePartij({ empty: true })).toEqual({ empty: true });
    expect(validatePartij({ ...partij, status: 'raar' })).toBeNull();
    expect(validatePartij({ ...partij, gamesWon: [3] })).toBeNull();
    expect(validatePartij({ ...partij, games: [[11]] })).toBeNull();
    expect(validatePartij('nope')).toBeNull();
  });

  it('the order of games without a score is kept when it fits', () => {
    const base = { status: 'finished', games: [[8, 11], [11, 3], [11, 0]], gamesWon: [3, 1], winner: 1 };
    expect(validatePartij({ ...base, order: [1, 0, 0, 0] }).order).toEqual([1, 0, 0, 0]);
    expect(validatePartij(base).order).toBeUndefined();
    // Not as many scored games as `games`, more unscored wins than games won, or junk: left out
    expect(validatePartij({ ...base, order: [1, 0, 0] }).order).toBeUndefined();
    expect(validatePartij({ ...base, order: [2, 2, 0, 0, 0] }).order).toBeUndefined();
    expect(validatePartij({ ...base, order: [1, 0, 0, 3] }).order).toBeUndefined();
    expect(validatePartij({ ...base, order: 'nope' }).order).toBeUndefined();
    expect(validatePartij({ ...base, order: [1, 1, 1, 1, 1, 1, 1, 0] }).order).toBeUndefined();
  });

  it('a partij that was not played out keeps how it ended, and nothing else', () => {
    const ended = validatePartij({ status: 'finished', games: [[0, 11], [0, 11], [0, 11]], gamesWon: [0, 3], winner: 2, end: 'walkover', endAfter: 0 });
    expect(ended).toMatchObject({ end: 'walkover', endAfter: 0, gamesWon: [0, 3] });
    expect(validatePartij({ status: 'finished', gamesWon: [3, 1], winner: 1, end: 'retired', endAfter: 2 })).toMatchObject({ end: 'retired', endAfter: 2 });
    expect(validatePartij({ status: 'finished', gamesWon: [3, 1], winner: 1, end: 'retired' }).endAfter).toBeUndefined();
    const odd = validatePartij({ status: 'finished', gamesWon: [3, 1], winner: 1, end: 'banana', endAfter: 2 });
    expect(odd.end).toBeUndefined();
    expect(odd.endAfter).toBeUndefined();
    expect(validatePartij({ ...partij }).end).toBeUndefined();
    expect(validatePartij({ status: 'finished', gamesWon: [3, 1], winner: 1, end: 'retired', endAfter: 99 }).endAfter).toBeUndefined();
  });
});

describe('team sessions', () => {
  it('create, fill the partijen, read and delete', async () => {
    const created = await call('POST', '/api/team', header);
    expect(created.status).toBe(201);
    const { id, writeKey, ownerKey, url } = created.json;
    expect(id).toMatch(/^[a-z0-9]{12}$/);
    expect(url).toBe(`${BASE}/t/${id}`);

    const empty = await call('GET', `/api/team/${id}`);
    expect(empty.json.team).toEqual({ home: 'All Inn Squash 8', away: 'Squash Delft 8', date: DAY });
    expect(empty.json.partijen).toEqual({});

    // Two phones, two slots: each writes its own
    expect((await call('PUT', `/api/team/${id}/partij/1`, partij, writeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}/partij/3`, { status: 'finished', gamesWon: [0, 3], winner: 2 }, writeKey)).status).toBe(204);
    const read = await call('GET', `/api/team/${id}`);
    expect(Object.keys(read.json.partijen)).toEqual(['1', '3']);
    expect(read.json.partijen['1'].p1).toBe('Gerd-Jan');
    expect(read.json.partijen['3'].p1).toBe('');
    expect(read.json.partijen['3'].winner).toBe(2);

    // Another update of slot 1 leaves slot 3 alone; a slot can be cleared
    await call('PUT', `/api/team/${id}/partij/1`, { ...partij, score: [4, 2] }, writeKey);
    expect((await call('GET', `/api/team/${id}`)).json.partijen['3']).toBeTruthy();
    expect((await call('PUT', `/api/team/${id}/partij/3`, { empty: true }, writeKey)).status).toBe(204);
    expect(Object.keys((await call('GET', `/api/team/${id}`)).json.partijen)).toEqual(['1']);

    // New team names
    expect((await call('PUT', `/api/team/${id}`, { ...header, away: 'Delft 7' }, ownerKey)).status).toBe(204);
    expect((await call('GET', `/api/team/${id}`)).json.team.away).toBe('Delft 7');

    expect((await call('DELETE', `/api/team/${id}`, undefined, ownerKey)).status).toBe(204);
    expect((await call('GET', `/api/team/${id}`)).status).toBe(404);
    expect((await call('PUT', `/api/team/${id}/partij/1`, partij, writeKey)).status).toBe(404);
  });

  it('the SBN team pages go to whoever joins, and stay when an older app renames nothing', async () => {
    const uuid = '0F1E2D3C-4B5A-6978-8A9B-0C1D2E3F4A5B';
    const created = await call('POST', '/api/team', { ...header, homeTeam: `${uuid}/12`, awayTeam: `${uuid}/7` });
    const { id, ownerKey } = created.json;
    expect((await call('GET', `/api/team/${id}`)).json.team.awayTeam).toBe(`${uuid}/7`);
    // An app before 3.2 build 4 sends the header without them
    expect((await call('PUT', `/api/team/${id}`, header, ownerKey)).status).toBe(204);
    expect((await call('GET', `/api/team/${id}`)).json.team.homeTeam).toBe(`${uuid}/12`);
    // Another opponent: the old pages no longer fit
    expect((await call('PUT', `/api/team/${id}`, { ...header, away: 'Delft 7' }, ownerKey)).status).toBe(204);
    expect((await call('GET', `/api/team/${id}`)).json.team.awayTeam).toBeUndefined();
  });

  it('wrong key, wrong slot and odd bodies are refused', async () => {
    const { id, writeKey, ownerKey } = (await call('POST', '/api/team', header)).json;
    expect((await call('PUT', `/api/team/${id}/partij/1`, partij, 'nope')).status).toBe(401);
    expect((await call('PUT', `/api/team/${id}/partij/1`, partij)).status).toBe(401);
    expect((await call('PUT', `/api/team/${id}/partij/5`, partij, writeKey)).status).toBe(404);
    expect((await call('PUT', `/api/team/${id}/partij/0`, partij, writeKey)).status).toBe(404);
    expect((await call('PUT', `/api/team/${id}/partij/1`, { ...partij, status: 'x' }, writeKey)).status).toBe(400);
    expect((await call('POST', '/api/team', { home: 'Alleen een team' })).status).toBe(400);
    expect((await call('DELETE', `/api/team/${id}`, undefined, 'nope')).status).toBe(401);
    expect((await call('GET', '/api/team/abc')).status).toBe(404);
    expect((await call('GET', '/api/team/aaaaaaaaaaaa')).status).toBe(404);
    expect((await call('PATCH', `/api/team/${id}`, {}, writeKey)).status).toBe(405);
  });

  it('the invitation key writes partijen; only the owner key changes the team or ends it', async () => {
    const { id, writeKey, ownerKey } = (await call('POST', '/api/team', header)).json;
    expect(ownerKey).toBeTruthy();
    expect(ownerKey).not.toBe(writeKey);
    // A teammate with the invitation: writes a partij, cannot rename or wipe the evening
    expect((await call('PUT', `/api/team/${id}/partij/2`, partij, writeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}`, { ...header, away: 'Anders' }, writeKey)).status).toBe(401);
    expect((await call('DELETE', `/api/team/${id}`, undefined, writeKey)).status).toBe(401);
    expect((await call('GET', `/api/team/${id}`)).json.partijen['2']).toBeTruthy();
    // The owner may
    expect((await call('PUT', `/api/team/${id}`, { ...header, away: 'Delft 7' }, ownerKey)).status).toBe(204);
    expect((await call('DELETE', `/api/team/${id}`, undefined, ownerKey)).status).toBe(204);
  });

  it('verify tells a wrong key from a right one and what the key may do', async () => {
    const { id, writeKey, ownerKey } = (await call('POST', '/api/team', header)).json;
    expect((await call('GET', `/api/team/${id}/verify`, undefined, writeKey)).json).toEqual({ role: 'writer' });
    expect((await call('GET', `/api/team/${id}/verify`, undefined, ownerKey)).json).toEqual({ role: 'owner' });
    expect((await call('GET', `/api/team/${id}/verify`, undefined, 'nope')).status).toBe(401);
    expect((await call('GET', `/api/team/${id}/verify`)).status).toBe(401);
    expect((await call('GET', '/api/team/aaaaaaaaaaaa/verify', undefined, writeKey)).status).toBe(404);
  });

  it('the referee key writes every partij since 4.2, until the owner takes the opponent off', async () => {
    const { id, writeKey, ownerKey, refereeKey } = (await call('POST', '/api/team', { ...header, refereeSlots: [3, 2] })).json;
    expect(refereeKey).toBeTruthy();
    expect([writeKey, ownerKey]).not.toContain(refereeKey);
    expect((await call('GET', `/api/team/${id}/verify`, undefined, refereeKey)).json).toEqual({ role: 'referee', slots: [2, 3] });
    // Every partij and its photos (one page for both teams); not the header, not the end
    expect((await call('PUT', `/api/team/${id}/partij/2`, partij, refereeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}/partij/1`, partij, refereeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}/partij/4/photos`, { p1: null, p2: null }, refereeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}/partij/3/photos`, { p1: null, p2: null }, refereeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}`, header, refereeKey)).status).toBe(401);
    expect((await call('DELETE', `/api/team/${id}`, undefined, refereeKey)).status).toBe(401);
    // The team key still writes every partij
    expect((await call('PUT', `/api/team/${id}/partij/3`, partij, writeKey)).status).toBe(204);
    // The owner changes which partijen the opponent referees, or takes the opponent off
    expect((await call('PUT', `/api/team/${id}/referee`, { slots: [3] }, writeKey)).status).toBe(401);
    expect((await call('PUT', `/api/team/${id}/referee`, { slots: [5] }, ownerKey)).status).toBe(400);
    expect((await call('PUT', `/api/team/${id}/referee`, { slots: [3] }, ownerKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}/partij/2`, partij, refereeKey)).status).toBe(204);
    expect((await call('PUT', `/api/team/${id}/referee`, { slots: [] }, ownerKey)).status).toBe(204);
    expect((await call('GET', `/api/team/${id}/verify`, undefined, refereeKey)).json).toEqual({ role: 'referee', slots: [] });
    expect((await call('PUT', `/api/team/${id}/partij/3`, partij, refereeKey)).status).toBe(401);
    expect((await call('PUT', `/api/team/${id}/partij/3/photos`, { p1: null, p2: null }, refereeKey)).status).toBe(401);
    // Viewers never see the key or the slots
    expect((await call('GET', `/api/team/${id}`)).text).not.toContain(refereeKey);
  });

  it('without referee slots there is no referee key, as before', async () => {
    const created = (await call('POST', '/api/team', header)).json;
    expect(created.refereeKey).toBeUndefined();
    expect((await call('PUT', `/api/team/${created.id}/referee`, { slots: [1] }, created.ownerKey)).status).toBe(409);
    const odd = (await call('POST', '/api/team', { ...header, refereeSlots: [1, 1] })).json;
    expect(odd.refereeKey).toBeUndefined();
  });

  it('a partij cannot show more games than it takes to win', async () => {
    const { id, writeKey } = (await call('POST', '/api/team', header)).json;
    const put = (body) => call('PUT', `/api/team/${id}/partij/1`, body, writeKey);
    expect((await put({ status: 'between', gamesWon: [7, 0] })).status).toBe(400);
    expect((await put({ status: 'between', bestOf: 5, gamesWon: [4, 0] })).status).toBe(400);
    expect((await put({ status: 'finished', bestOf: 5, gamesWon: [3, 3] })).status).toBe(400);
    expect((await put({ status: 'finished', bestOf: 3, gamesWon: [2, 1] })).status).toBe(204);
    expect((await put({ status: 'finished', bestOf: 5, gamesWon: [3, 2] })).status).toBe(204);
  });

  it('viewers get every change and the end over SSE', async () => {
    const { id, writeKey, ownerKey } = (await call('POST', '/api/team', header)).json;
    const events = await openEvents(id);
    expect(events.status).toBe(200);
    await call('PUT', `/api/team/${id}/partij/2`, partij, writeKey);
    await call('PUT', `/api/team/${id}/partij/2`, { ...partij, score: [5, 2] }, writeKey);
    const got = await events.read(3);
    expect(got.map((e) => e.event)).toEqual(['state', 'state', 'state']);
    expect(got[0].data.partijen).toEqual({});
    expect(got[2].data.partijen['2'].score).toEqual([5, 2]);
    await call('DELETE', `/api/team/${id}`, undefined, ownerKey);
    const all = await events.read(4);
    expect(all[3].event).toBe('ended');
    expect(all[3].data.partijen['2']).toBeTruthy();
    events.close();
  });

  it('the link preview of a team match follows the starter\'s language', async () => {
    const { id, writeKey } = (await call('POST', '/api/team', { home: 'All Inn 8', away: 'Delft 8', date: DAY, lang: 'en' })).json;
    await call('PUT', `/api/team/${id}/partij/1`, { status: 'finished', gamesWon: [3, 0], winner: 1 }, writeKey);
    const page = await call('GET', `/t/${id}`);
    expect(page.text).toContain('<title>🔴 Live: All Inn 8 – Delft 8 · matches 1-0</title>');
    expect(page.text).toContain('Follow the team match live in SquashAnalyzer');
    // The team names stay as they were sent
    expect((await call('GET', `/api/team/${id}`)).json.team).toEqual({ home: 'All Inn 8', away: 'Delft 8', date: DAY });
  });

  it('the page shows the teams and the partijen in the link preview, and escapes them', async () => {
    const { id, writeKey } = (await call('POST', '/api/team', { home: 'All <Inn> 8', away: 'Delft & Co', date: DAY })).json;
    await call('PUT', `/api/team/${id}/partij/1`, { status: 'finished', gamesWon: [3, 0], winner: 1 }, writeKey);
    await call('PUT', `/api/team/${id}/partij/2`, { status: 'finished', gamesWon: [1, 3], winner: 2 }, writeKey);
    const page = await call('GET', `/t/${id}`);
    expect(page.status).toBe(200);
    expect(page.headers.get('content-type')).toContain('text/html');
    expect(page.text).toContain(`<title>🔴 Live: All Inn 8 – Delft &amp; Co · partijen 1-1</title>`);
    expect(page.text).toContain(`var id = "${id}"`);
    expect(page.text).not.toContain('{{');
    // The lock screen button opens the app with the team match
    expect(page.text).toContain('Volg op je vergrendelscherm');
    expect(page.text).toContain("'https://squashanalyzer.com/volg/#team/' + id");
    // Unknown or odd ids: the "afgelopen" page, never an echo of the id
    const gone = await call('GET', '/t/aaaaaaaaaaaa');
    expect(gone.text).toContain('<title>SquashAnalyzer · teamwedstrijd</title>');
    const odd = await call('GET', '/t/%3Cscript%3E');
    expect(odd.text).toContain('var id = ""');
  });

  it('an idle team match is removed by its alarm, two hours after the last update', async () => {
    const { id, writeKey, ownerKey } = (await call('POST', '/api/team', header)).json;
    await call('PUT', `/api/team/${id}/partij/4`, partij, writeKey);
    expect(await runDurableObjectAlarm(teamStub(id))).toBe(true);
    expect((await call('GET', `/api/team/${id}`)).status).toBe(404);
  });

  it('team matches count in the health check and are released', async () => {
    const before = (await call('GET', '/health')).json.sessions;
    const { id, writeKey, ownerKey } = (await call('POST', '/api/team', header)).json;
    expect((await call('GET', '/health')).json.sessions).toBe(before + 1);
    await call('DELETE', `/api/team/${id}`, undefined, ownerKey);
    expect((await call('GET', '/health')).json.sessions).toBe(before);
  });
});
