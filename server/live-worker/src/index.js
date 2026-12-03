// Squash Analyzer — live meekijken on Cloudflare Workers (the beta of
// server/live). Same API as the Node version: the app creates a session,
// sends the whole match state after every rally and deletes the session when
// the match is over; viewers follow it in the browser through Server-Sent
// Events. One Durable Object per session holds the state (see session.js),
// one more counts creations and sessions (limiter.js), and one keeps the
// usage counts per day without anything personal (stats.js). Nothing leaves
// Cloudflare's edge, and a session is gone two hours after its last update.

import {
  cleanLang, cleanPhoto, cleanRefereeSlots, escapeHtml, ID_PATTERN, MAX_PHOTO_BYTES, newSessionId, newWriteKey, readJson, SLOTS, validatePartij,
  validateSnapshot, validateTeamHeader,
} from './validate.js';
import { readConfig } from './config.js';
import { previewLines } from './preview.js';
import { clubWalls, wallFor } from './club.js';
import { sameKey } from './viewer-session.js';
import { cleanDevice, followerStart, isAlertFollower, partijDecided, partijWinner, pushAvailability, validateFollower } from './push.js';
import { cleanParts, clubName, isSampleMatch, isTestTeam, totalsOf } from './stats.js';

export { LiveSession } from './session.js';
export { LiveLimiter } from './limiter.js';
export { TeamSession } from './team.js';
export { StatsCounter } from './stats.js';
export { ClubWall } from './club.js';

/** A follower registration: an FCM token may be up to 4096 characters */
const FOLLOWER_BODY_BYTES = 8192;

const JSON_HEADERS = {
  'Content-Type': 'application/json; charset=utf-8',
  'Cache-Control': 'no-store',
  'X-Content-Type-Options': 'nosniff',
};

function send(status, body, headers = {}) {
  const isJson = body !== undefined && typeof body !== 'string';
  return new Response(body === undefined ? null : isJson ? JSON.stringify(body) : body, {
    status,
    headers: { ...JSON_HEADERS, ...(isJson ? {} : { 'Content-Type': 'text/plain; charset=utf-8' }), ...headers },
  });
}

function bearer(request) {
  const header = request.headers.get('authorization') || '';
  return header.startsWith('Bearer ') ? header.slice(7) : '';
}

function baseUrl(request, config) {
  if (config.publicUrl) return config.publicUrl;
  const url = new URL(request.url);
  return `${url.protocol}//${url.host}`;
}

/** A viewer page from the static assets, with the link preview filled in */
async function renderPage(request, template, title, description, pageUrl, imageUrl, idJson) {
  const html = template
    .replaceAll('{{TITLE}}', escapeHtml(title))
    .replaceAll('{{DESCRIPTION}}', escapeHtml(description))
    .replaceAll('{{URL}}', escapeHtml(pageUrl))
    .replaceAll('{{IMAGE}}', escapeHtml(imageUrl))
    // In a script: a JSON string literal, "<" escaped so it cannot end the tag
    .replaceAll('{{ID_JSON}}', idJson.replace(/</g, '\\u003c'));
  return new Response(html, {
    status: 200,
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
      'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; img-src 'self'; frame-ancestors 'none'",
    },
  });
}

/**
 * The link preview texts per language. The preview (WhatsApp, iMessage) is
 * made once by a crawler, so it follows the language of the phone that started
 * the share (`lang` at POST), not the viewer's browser; the page itself picks
 * its language in the browser.
 */
const PREVIEW = {
  nl: {
    teamTitle: 'SquashAnalyzer · teamwedstrijd', team: 'Volg de teamwedstrijd live in SquashAnalyzer',
    teamOver: 'Deze teamwedstrijd is afgelopen.', partijen: 'partijen',
  },
  en: {
    teamTitle: 'SquashAnalyzer · team match', team: 'Follow the team match live in SquashAnalyzer',
    teamOver: 'This team match has ended.', partijen: 'matches',
  },
};

/** The `lang` of a POST that starts a share: in the JSON body, or `?lang=`; Dutch by default */
function requestLang(body, url) {
  if (body && typeof body === 'object' && body.lang !== undefined) return cleanLang(body.lang);
  return cleanLang(url.searchParams.get('lang'));
}

async function viewerPage(request, env, config, id, state, lang = 'nl') {
  const template = await (await env.ASSETS.fetch(new Request(new URL('/live.html', request.url)))).text();
  // The stand of the moment of sharing: the preview does not follow the match (preview.js)
  const { title, description } = previewLines(state ? state.snapshot : null, lang);
  const base = baseUrl(request, config);
  return renderPage(request, template, title, description, `${base}/l/${id}`, `${base}/logo.png`, JSON.stringify(id));
}

/** The team match page: "🔴 Live: All Inn Squash 8 – Squash Delft 8 · partijen 2-1" (partijen decide the evening) */
async function teamPage(request, env, config, id, state, lang = 'nl') {
  const template = await (await env.ASSETS.fetch(new Request(new URL('/team.html', request.url)))).text();
  const words = PREVIEW[lang] || PREVIEW.nl;
  let title = words.teamTitle;
  let description = words.teamOver;
  if (state) {
    const won = [0, 0];
    for (const slot of SLOTS) {
      const partij = state.partijen[slot];
      const winner = partij && partijDecided(partij) ? partijWinner(partij) : 0;
      if (winner) won[winner - 1] += 1;
    }
    title = `🔴 Live: ${state.team.home} – ${state.team.away} · ${words.partijen} ${won[0]}-${won[1]}`;
    description = words.team;
  }
  const base = baseUrl(request, config);
  return renderPage(request, template, title, description, `${base}/t/${id}`, `${base}/logo.png`, JSON.stringify(id));
}

/**
 * POST / DELETE .../followers of a live or team match: { platform, token,
 * sandbox?, alerts?, lang? } (lang "nl" or "en" for the alert texts, Dutch when missing). 400 invalid, 503 platform off (POST), 404 unknown,
 * 429 full, 201 registered, 204 forgotten. A team match also takes
 * `mode: "alerts"` with `device` (4.0: notifications only, see push.js); the
 * DELETE of such a follower sends the same mode. Counted as follower-team.
 * With `announce: true` a new alerts follower gets "Je team is begonnen" at
 * once (the account Worker signs teammates up this way, see TeamSession.announce);
 * with `start` too, the team stand goes on its lock screen with it (push.js followerStart).
 */
async function handleFollowers(request, env, config, session, unknownText, count, kind) {
  const input = await readJson(request, FOLLOWER_BODY_BYTES);
  const follower = validateFollower(input);
  // Alerts followers (4.0) are the players of a team match; a single match has none
  if (!follower || (isAlertFollower(follower) && kind !== 'follower-team')) {
    return send(400, { error: 'Ongeldige pushregistratie' });
  }
  if (request.method === 'DELETE') {
    const status = await session.removeFollower(follower);
    return status === 404 ? send(404, { error: unknownText }) : send(204);
  }
  if (!pushAvailability(env)[follower.platform]) {
    return send(503, { error: 'Meldingen op het vergrendelscherm staan op deze server uit' });
  }
  // Announced once: not again when the same phone is signed up a second time
  const announce = isAlertFollower(follower) && input.announce === true && !(await session.hasFollower(follower));
  const status = await session.addFollower(follower, baseUrl(request, config));
  if (status === 404) return send(404, { error: unknownText });
  if (status === 429) return send(429, { error: 'Te veel volgers voor deze wedstrijd' });
  if (announce) await session.announce(follower, followerStart(input, follower));
  await count(kind, { platform: follower.platform });
  return send(201, { ok: true });
}

/** A thumbnail as the viewer pages load it: never cached, gone with the session */
function photoResponse(photo) {
  if (!photo) return send(404, 'Not found');
  return new Response(photo, {
    status: 200,
    headers: {
      'Content-Type': 'image/jpeg',
      'Content-Length': String(photo.byteLength),
      // Not kept by browsers or Cloudflare: gone with the session
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
    },
  });
}

/**
 * The club screen, /c/<SBN club id>?k=<key> and its data under /api/club/<id>
 * (club.js). Without the right key the screen does not exist: 404, the same as
 * a club without a screen. The preview says nothing about the club.
 */
async function handleClub(request, env, config, parts, url) {
  const clubId = parts[0] === 'c' ? parts[1] : parts[2];
  const given = url.searchParams.get('k') || '';
  const club = clubWalls(env).find((wall) => wall.id === clubId && sameKey(given, wall.key));
  if (!club || request.method !== 'GET') return send(404, 'Not found');
  const wall = wallFor(env, config, club.id);
  if (parts[0] === 'c') {
    const template = await (await env.ASSETS.fetch(new Request(new URL('/club.html', request.url)))).text();
    const base = baseUrl(request, config);
    return renderPage(request, template, 'SquashAnalyzer · clubscherm', 'Alle live wedstrijden op één scherm',
      base, `${base}/logo.png`, JSON.stringify({ id: club.id, name: club.name }));
  }
  if (parts.length === 4 && parts[3] === 'events') {
    return wall.fetch(new Request(new URL('/events', request.url), { headers: request.headers, signal: request.signal }));
  }
  return parts.length === 3 ? send(200, await wall.state()) : send(404, 'Not found');
}

async function handle(request, env) {
  const config = readConfig(env);
  const url = new URL(request.url);
  const parts = url.pathname.split('/').filter(Boolean);
  const limiter = env.LIMITER.get(env.LIMITER.idFromName('global'));
  // The wedstrijd data (names, photos, the stand) stays in the jurisdiction of
  // LIVE_JURISDICTION ("eu"); sessions made before this setting are not found
  const where = (namespace) => (config.jurisdiction ? namespace.jurisdiction(config.jurisdiction) : namespace);
  const sessionFor = (id) => where(env.SESSION).get(where(env.SESSION).idFromName(id));
  const teamFor = (id) => where(env.TEAM).get(where(env.TEAM).idFromName(id));
  // The usage counts (stats.js): country and region as Cloudflare derives them
  // from the request, never the address itself; a failed count never fails a request
  const stats = where(env.STATS).get(where(env.STATS).idFromName('global'));
  const place = { country: request.cf && request.cf.country, region: request.cf && request.cf.region };
  const count = async (kind, fields) => {
    try { await stats.bump(kind, { ...place, ...fields }); } catch (error) { console.error('stats error', error && error.message); }
  };

  if (request.method === 'GET' && url.pathname === '/health') {
    return send(200, { ok: true, sessions: await limiter.count() });
  }
  if (request.method === 'GET' && url.pathname === '/logo.png') {
    return env.ASSETS.fetch(request);
  }
  if (request.method === 'GET' && parts[0] === 'l' && parts.length === 2) {
    // Only ids this server could have made reach the page (and its script)
    const pageId = ID_PATTERN.test(parts[1]) ? parts[1] : '';
    const state = pageId ? await sessionFor(pageId).state() : null;
    const lang = state ? await sessionFor(pageId).lang() : 'nl';
    return viewerPage(request, env, config, pageId, state, lang);
  }

  if (request.method === 'GET' && parts[0] === 't' && parts.length === 2) {
    const pageId = ID_PATTERN.test(parts[1]) ? parts[1] : '';
    const state = pageId ? await teamFor(pageId).state() : null;
    const lang = state ? await teamFor(pageId).lang() : 'nl';
    return teamPage(request, env, config, pageId, state, lang);
  }
  if ((parts[0] === 'c' && parts.length === 2) || (parts[0] === 'api' && parts[1] === 'club' && parts.length >= 3)) {
    return handleClub(request, env, config, parts, url);
  }
  if (parts[0] === 'api' && parts[1] === 'team') return handleTeam(request, env, config, parts, limiter, teamFor, count);

  // GET /api/push: which platforms this server can push to (lock screen)
  if (request.method === 'GET' && url.pathname === '/api/push') return send(200, pushAvailability(env));

  // GET /api/stats?from=YYYY-MM-DD&to=YYYY-MM-DD: the usage counts per day (stats.js), only
  // with the STATS_KEY secret (`wrangler secret put STATS_KEY`); without it the path does not exist
  if (request.method === 'GET' && url.pathname === '/api/stats') {
    const secret = String(env.STATS_KEY || '');
    if (!secret || bearer(request) !== secret) return send(404, 'Not found');
    const rows = await stats.rows(url.searchParams.get('from'), url.searchParams.get('to'));
    const appRows = await stats.appRows(url.searchParams.get('from'), url.searchParams.get('to'));
    const teamRows = await stats.teamRows(url.searchParams.get('from'), url.searchParams.get('to'));
    return send(200, { rows, appRows, teamRows, totals: totalsOf(rows, appRows) });
  }

  // POST /api/app/day: the app (3.1 and later) reports at most once a day that it
  // was used ({ platform, version, lang, parts?, open?, first? }), without any id
  // (docs/voorstel-gebruikstelling-app.md). Always 204: the app needs no answer.
  if (request.method === 'POST' && url.pathname === '/api/app/day') {
    const ip = request.headers.get('cf-connecting-ip') || 'unknown';
    const body = await readJson(request);
    if (body && typeof body === 'object' && (await limiter.allowReport(ip))) {
      const fields = { ...place, platform: body.platform, version: body.version, lang: requestLang(body, url) };
      const kinds = [];
      if (body.open !== false) kinds.push('app');
      if (body.first === true) kinds.push('app-first');
      for (const part of cleanParts(body.parts)) kinds.push(`app-${part}`);
      for (const kind of kinds) {
        try { await stats.bumpApp(kind, fields); } catch (error) { console.error('stats error', error && error.message); }
      }
    }
    return send(204);
  }

  if (parts[0] !== 'api' || parts[1] !== 'live') return send(404, 'Not found');
  const id = parts[2];

  // POST /api/live: new session
  if (request.method === 'POST' && parts.length === 2) {
    // Cloudflare sets CF-Connecting-IP itself; nobody can forge it here
    const ip = request.headers.get('cf-connecting-ip') || 'unknown';
    if (!(await limiter.allowCreate(ip))) return send(429, { error: 'Te veel nieuwe sessies, probeer het zo opnieuw' });
    // The snapshot, with the app's language next to it (3.0 and later, optional)
    const body = await readJson(request);
    const snapshot = validateSnapshot(body);
    if (!snapshot) return send(400, { error: 'Ongeldige stand' });
    const lang = requestLang(body, url);
    let newId = newSessionId();
    const key = newWriteKey();
    if (!(await limiter.register(newId))) return send(503, { error: 'Even geen ruimte voor nieuwe livewedstrijden' });
    // An id already in use (practically never): pick another. The colliding id
    // belongs to the session that has it: it is not released here.
    while (!(await sessionFor(newId).create(key, snapshot, newId, lang))) {
      newId = newSessionId();
      if (!(await limiter.register(newId))) return send(503, { error: 'Even geen ruimte voor nieuwe livewedstrijden' });
    }
    await count('live', { platform: body.platform, lang, test: isSampleMatch(snapshot.p1, snapshot.p2) });
    return send(201, { id: newId, writeKey: key, url: `${baseUrl(request, config)}/l/${newId}` });
  }

  if (!id || !ID_PATTERN.test(id) || parts.length > 5) return send(404, 'Not found');
  const session = sessionFor(id);

  // GET /api/live/:id/photo/1 or 2: a player's thumbnail, for the viewer page
  if (request.method === 'GET' && parts[3] === 'photo' && parts.length === 5) {
    const index = parts[4] === '1' ? 1 : parts[4] === '2' ? 2 : 0;
    return photoResponse(index ? await session.photo(index) : null);
  }
  if (parts.length === 5) return send(404, 'Not found');

  // GET /api/live/:id/events: Server-Sent Events for viewers, served by the session itself
  if (request.method === 'GET' && parts[3] === 'events') {
    const stream = await session.fetch(new Request(new URL('/events', request.url), { headers: request.headers, signal: request.signal }));
    if (stream.status === 200) await count('viewer-live', {});
    return stream;
  }

  // POST / DELETE /api/live/:id/followers: a phone follows the match on its lock
  // screen ({ platform, token, sandbox? }). No key: anyone with the link may watch.
  if (parts[3] === 'followers' && parts.length === 4 && (request.method === 'POST' || request.method === 'DELETE')) {
    return handleFollowers(request, env, config, session, 'Onbekende sessie', count, 'follower-live');
  }
  if (parts.length !== 3 && !(parts.length === 4 && parts[3] === 'photos')) return send(404, 'Not found');

  // GET /api/live/:id: current state
  if (request.method === 'GET' && parts.length === 3) {
    const state = await session.state();
    return state ? send(200, state) : send(404, { error: 'Afgelopen' });
  }

  const key = bearer(request);
  const answer = (status) => {
    if (status === 404) return send(404, { error: 'Onbekende sessie' });
    if (status === 401) return send(401, { error: 'Geen toegang' });
    return send(204);
  };

  // PUT /api/live/:id/photos: the players' thumbnails, once after creating
  // ({ p1, p2 }: base64 JPEG or null; a missing or invalid one is no photo)
  if (request.method === 'PUT' && parts[3] === 'photos') {
    const body = await readJson(request, MAX_PHOTO_BYTES * 3);
    if (!body || typeof body !== 'object') return send(400, { error: "Ongeldige foto's" });
    return answer(await session.setPhotos(key, cleanPhoto(body.p1), cleanPhoto(body.p2)));
  }
  if (parts.length !== 3) return send(404, 'Not found');

  // PUT /api/live/:id: the whole new state
  if (request.method === 'PUT') {
    const snapshot = validateSnapshot(await readJson(request));
    if (!snapshot) return send(400, { error: 'Ongeldige stand' });
    return answer(await session.update(key, snapshot));
  }

  // DELETE /api/live/:id: match over, gone at once
  if (request.method === 'DELETE') {
    return answer(await session.remove(key));
  }
  return send(405, 'Method not allowed');
}

/**
 * /api/team: a live team match (Competitie). POST makes one (id, team key for
 * the invitation, owner key for the starter, viewer link); every phone with the
 * team key PUTs its partij to /api/team/:id/partij/:slot; only the owner key
 * changes the team names (PUT) or ends it (DELETE); GET /verify tells what a key
 * may do; viewers read it or follow /events. Photos per slot (PUT
 * /partij/:slot/photos, GET /photo/:slot/:n) and lock screen followers
 * (/followers) as for a live match.
 */
async function handleTeam(request, env, config, parts, limiter, teamFor, count) {
  const id = parts[2];

  // POST /api/team: a new team match
  if (request.method === 'POST' && parts.length === 2) {
    const ip = request.headers.get('cf-connecting-ip') || 'unknown';
    if (!(await limiter.allowCreate(ip))) return send(429, { error: 'Te veel nieuwe sessies, probeer het zo opnieuw' });
    const body = await readJson(request);
    const team = validateTeamHeader(body);
    if (!team) return send(400, { error: 'Ongeldige teamwedstrijd' });
    const lang = requestLang(body, new URL(request.url));
    let newId = newSessionId();
    const key = newWriteKey();
    const ownerKey = newWriteKey();
    // 4.0: a key for the opponent, only for the partijen they referee
    const refereeSlots = cleanRefereeSlots(body.refereeSlots);
    const referee = refereeSlots ? { key: newWriteKey(), slots: refereeSlots } : null;
    if (!(await limiter.register(`t:${newId}`))) return send(503, { error: 'Even geen ruimte voor nieuwe livewedstrijden' });
    while (!(await teamFor(newId).create(key, ownerKey, team, newId, lang, referee))) {
      newId = newSessionId();
      if (!(await limiter.register(`t:${newId}`))) return send(503, { error: 'Even geen ruimte voor nieuwe livewedstrijden' });
    }
    await count(team.clubScreen === false ? 'team-only' : 'team',
      { platform: body.platform, lang, club: clubName(team.home), team: team.home, test: isTestTeam(team.home, team.away) });
    const created = { id: newId, writeKey: key, ownerKey, url: `${baseUrl(request, config)}/t/${newId}` };
    if (referee) created.refereeKey = referee.key;
    return send(201, created);
  }

  if (!id || !ID_PATTERN.test(id) || parts.length > 6) return send(404, 'Not found');
  const session = teamFor(id);

  // GET /api/team/:id/photo/:slot/:n: the home (1) or away (2) player's thumbnail of a slot
  if (request.method === 'GET' && parts[3] === 'photo' && parts.length === 6) {
    const slot = Number(parts[4]);
    const index = parts[5] === '1' ? 1 : parts[5] === '2' ? 2 : 0;
    return photoResponse(SLOTS.includes(slot) && index ? await session.photo(slot, index) : null);
  }

  // POST / DELETE /api/team/:id/followers: lock screen, as for a live match
  if (parts[3] === 'followers' && parts.length === 4 && (request.method === 'POST' || request.method === 'DELETE')) {
    return handleFollowers(request, env, config, session, 'Onbekende teamwedstrijd', count, 'follower-team');
  }

  // GET /api/team/:id/verify: does this key work, and what may it do ("owner",
  // "writer", or "referee" with the slots it may write)
  if (request.method === 'GET' && parts[3] === 'verify' && parts.length === 4) {
    const access = await session.access(bearer(request));
    if (access === 404) return send(404, { error: 'Onbekende teamwedstrijd' });
    if (access === 401) return send(401, { error: 'Geen toegang' });
    return send(200, typeof access === 'string' ? { role: access } : access);
  }

  // GET /api/team/:id/events: Server-Sent Events for viewers
  if (request.method === 'GET' && parts[3] === 'events' && parts.length === 4) {
    const stream = await session.fetch(new Request(new URL('/events', request.url), { headers: request.headers, signal: request.signal }));
    if (stream.status === 200) await count('viewer-team', {});
    return stream;
  }

  // GET /api/team/:id: the current state
  if (request.method === 'GET' && parts.length === 3) {
    const state = await session.state();
    return state ? send(200, state) : send(404, { error: 'Afgelopen' });
  }

  const key = bearer(request);
  const answer = (status) => {
    if (status === 404) return send(404, { error: 'Onbekende teamwedstrijd' });
    if (status === 401) return send(401, { error: 'Geen toegang' });
    return send(204);
  };

  // PUT /api/team/:id/partij/:slot/photos: the slot's thumbnails ({ p1: home, p2: away },
  // base64 JPEG or null; a missing or invalid one is no photo)
  if (request.method === 'PUT' && parts[3] === 'partij' && parts[5] === 'photos' && parts.length === 6) {
    const slot = Number(parts[4]);
    if (!SLOTS.includes(slot)) return send(404, 'Not found');
    const body = await readJson(request, MAX_PHOTO_BYTES * 3);
    if (!body || typeof body !== 'object') return send(400, { error: "Ongeldige foto's" });
    return answer(await session.setPhotos(key, slot, cleanPhoto(body.p1), cleanPhoto(body.p2)));
  }
  if (parts.length === 6) return send(404, 'Not found');

  // PUT /api/team/:id/partij/:slot: one partij of this phone
  if (request.method === 'PUT' && parts[3] === 'partij' && parts.length === 5) {
    const slot = Number(parts[4]);
    if (!SLOTS.includes(slot)) return send(404, 'Not found');
    const partij = validatePartij(await readJson(request));
    if (!partij) return send(400, { error: 'Ongeldige partij' });
    // 4.0: the writing phone's install id; it gets no alert about its own partij
    return answer(await session.setPartij(key, slot, partij, cleanDevice(request.headers.get('x-squash-device'))));
  }
  // PUT /api/team/:id/referee: which partijen the opponent referees (owner key)
  if (request.method === 'PUT' && parts[3] === 'referee' && parts.length === 4) {
    const body = await readJson(request);
    const slots = cleanRefereeSlots(body && body.slots);
    if (!slots) return send(400, { error: 'Ongeldige partijen' });
    const status = await session.setRefereeSlots(key, slots);
    if (status === 409) return send(409, { error: 'Geen tegenstander' });
    return answer(status);
  }
  if (parts.length !== 3) return send(404, 'Not found');

  // PUT /api/team/:id: new team names or day
  if (request.method === 'PUT') {
    const team = validateTeamHeader(await readJson(request));
    if (!team) return send(400, { error: 'Ongeldige teamwedstrijd' });
    return answer(await session.setTeam(key, team));
  }

  // DELETE /api/team/:id: live stopped, gone at once
  if (request.method === 'DELETE') return answer(await session.remove(key));
  return send(405, 'Method not allowed');
}

export default {
  async fetch(request, env) {
    try {
      return await handle(request, env);
    } catch (error) {
      // A failure the client did not cause is logged (Observability shows it, without request data)
      if (!error.status) console.error('worker error', error && error.message);
      return send(error.status || 500, { error: error.status ? error.message : 'Serverfout' });
    }
  },
};
