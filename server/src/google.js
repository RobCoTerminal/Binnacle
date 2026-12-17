// Google, as the Worker alone talks to it (docs/google.md, sections 1 and 2).
// Every Google request is built here, from a chart square or a snapped origin
// the Worker has already checked; nothing else the phone sends reaches Google.
// The key goes only in the X-Goog-Api-Key header. Neither it nor Google's own
// answer to a failed call is ever passed on or logged.

import { fail } from './http.js';
import { CHARTS } from './rules.js';

export const SEARCH_URL = 'https://places.googleapis.com/v1/places:searchText';
export const ROUTES_URL = 'https://routes.googleapis.com/directions/v2:computeRoutes';

// Text Search's Enterprise fields, exactly docs/google.md's list. Never
// reviews or any Atmosphere field (servesBeer, routingSummaries…): they raise
// every request to the dearer SKU.
export const SEARCH_FIELDS = [
  'places.id',
  'places.displayName',
  'places.location',
  'places.rating',
  'places.userRatingCount',
  'places.currentOpeningHours.openNow',
  'places.currentOpeningHours.nextCloseTime',
  'places.currentOpeningHours.nextOpenTime',
  'places.businessStatus',
  'places.primaryType',
  'places.types',
  'places.shortFormattedAddress',
  'places.googleMapsUri',
  'places.attributions',
  'nextPageToken',
].join(',');

// The Routes API's Essentials tier: duration and distance, nothing else.
export const ROUTES_FIELDS = 'routes.duration,routes.distanceMeters';

// A Web Mercator tile's corners: low is south-west, high is north-east.
const tileLng = (x, n) => (x / n) * 360 - 180;
const tileLat = (y, n) => (Math.atan(Math.sinh(Math.PI * (1 - (2 * y) / n))) * 180) / Math.PI;

export function tileBounds({ z, x, y }) {
  const n = 2 ** z;
  return {
    low: { latitude: tileLat(y + 1, n), longitude: tileLng(x, n) },
    high: { latitude: tileLat(y, n), longitude: tileLng(x + 1, n) },
  };
}

const headers = (key, fields) => ({ 'Content-Type': 'application/json', 'X-Goog-Api-Key': key, 'X-Goog-FieldMask': fields });

// Text Search (New) over one chart square: the one fixed query, nearest first,
// 20 at most. The location restriction is always sent, so Google never falls
// back to biasing by the caller's address, which would be Cloudflare's.
export function searchRequest(key, square, openNow) {
  const body = {
    ...CHARTS.search,
    openNow,
    rankPreference: 'DISTANCE',
    pageSize: CHARTS.pageSize,
    locationRestriction: { rectangle: tileBounds(square) },
  };
  return { url: SEARCH_URL, init: { method: 'POST', headers: headers(key, SEARCH_FIELDS), body: JSON.stringify(body) } };
}

// computeRoutes from a snapped origin to a place, one travel mode. Driving is
// traffic-unaware (the Essentials tier); walking takes no routing preference.
export function routeRequest(key, origin, place, travelMode) {
  const body = {
    origin: { location: { latLng: { latitude: origin.latitude, longitude: origin.longitude } } },
    destination: { placeId: place },
    travelMode,
    ...(travelMode === 'DRIVE' ? { routingPreference: 'TRAFFIC_UNAWARE' } : {}),
  };
  return { url: ROUTES_URL, init: { method: 'POST', headers: headers(key, ROUTES_FIELDS), body: JSON.stringify(body) } };
}

// Google's day, when its daily quotas reset: midnight Pacific time. `day` is
// that calendar date as days since 1970; `next` is when the next one starts.
const PACIFIC = new Intl.DateTimeFormat('en-US', {
  timeZone: CHARTS.googleZone,
  hourCycle: 'h23',
  year: 'numeric',
  month: 'numeric',
  day: 'numeric',
  hour: 'numeric',
  minute: 'numeric',
  second: 'numeric',
});

function wall(t) {
  const p = Object.fromEntries(PACIFIC.formatToParts(new Date(t * 1000)).map((x) => [x.type, Number(x.value)]));
  const date = Date.UTC(p.year, p.month - 1, p.day) / 1000;
  return { date, offset: date + p.hour * 3600 + p.minute * 60 + p.second - t };
}

export function googleDay(now) {
  const { date, offset } = wall(now);
  const midnight = date + 86400;
  // Clocks change at 02:00, never across midnight, so the offset an hour
  // either side of the next midnight is the one at it.
  const next = midnight - wall(midnight - offset).offset;
  return { day: date / 86400, next };
}

// Calls Google and returns its JSON answer, or throws the server's own error.
export async function ask(outbound, { url, init }, now) {
  let res;
  try {
    res = await outbound(url, { ...init, signal: AbortSignal.timeout(CHARTS.timeout * 1000) });
  } catch {
    throw fail(502, 'charts_unavailable', { retryAfter: CHARTS.retryFailed });
  }
  if (!res.ok) throw await failure(res, now);
  try {
    return await res.json();
  } catch {
    throw fail(502, 'charts_unavailable', { retryAfter: CHARTS.retryFailed });
  }
}

// Whether Google's error names the key. Its frontend answers a wrong or deleted
// key with 400 INVALID_ARGUMENT, not 401 or 403: an ErrorInfo detail gives the
// reason API_KEY_INVALID (every API_KEY_ reason is the key's), and the message
// reads "API key not valid". That's how googleapis.com answers for other APIs;
// it isn't verified from Places or Routes (docs/harbour-api.md, "Not verified").
function namesTheKey(error) {
  const details = Array.isArray(error.details) ? error.details : [];
  if (details.some((d) => typeof d?.reason === 'string' && d.reason.startsWith('API_KEY_'))) return true;
  return error.status === 'INVALID_ARGUMENT' && typeof error.message === 'string' && /\bAPI key\b/i.test(error.message);
}

// What a failed Google call becomes. Google's body is read here only to tell a
// daily quota from a per-minute one and a refused key from a refused request,
// and goes no further.
async function failure(res, now) {
  let said = '';
  try {
    said = await res.text();
  } catch {
    // an unreadable body says nothing more
  }
  let error = {};
  try {
    const e = JSON.parse(said)?.error;
    if (e && typeof e === 'object') error = e;
  } catch {
    // not JSON
  }
  if (res.status === 429 || error.status === 'RESOURCE_EXHAUSTED') {
    // Google's wording for its daily quota isn't verified (docs/google.md, section 6).
    const daily = /per\s*day|daily/i.test(said);
    return fail(503, 'charts_spent', { retryAfter: daily ? googleDay(now).next - now : CHARTS.retryMinute });
  }
  // A refused key: wrong or deleted (a 400 that names the key), restricted to
  // other APIs, the API not enabled, or billing off. Waiting won't mend it.
  if (res.status === 401 || res.status === 403 || (res.status === 400 && namesTheKey(error))) return fail(500, 'not_configured');
  if (res.status >= 500) return fail(502, 'charts_unavailable', { retryAfter: CHARTS.retryFailed });
  // Anything else won't change by waiting: an unknown place, or a request Google no longer takes.
  return fail(502, 'charts_unavailable');
}

const text = (v) => (typeof v === 'string' && v.length > 0 ? v : undefined);
const number = (v) => (typeof v === 'number' && Number.isFinite(v) ? v : undefined);
const count = (v) => (Number.isSafeInteger(v) && v >= 0 ? v : undefined);
const time = (v) => {
  const t = typeof v === 'string' ? Date.parse(v) : NaN;
  return Number.isFinite(t) ? Math.floor(t / 1000) : undefined;
};

function attributionsOf(v) {
  if (!Array.isArray(v)) return undefined;
  const out = v
    .filter((a) => a && typeof a === 'object' && text(a.provider))
    .map((a) => ({ provider: a.provider, providerUri: text(a.providerUri) }));
  return out.length ? out : undefined;
}

// A search answer, trimmed to what the app reads: the places with a name and a
// location that aren't closed for good or for now (as `GooglePlaces.decodeAnswer`
// keeps them), each in the server's own shape; how many Google returned before
// any were dropped, which is how the survey judges a full answer; and whether
// Google had more. Times are seconds since 1970, as everywhere in the API.
export function trimSearch(answer) {
  const raw = Array.isArray(answer?.places) ? answer.places : [];
  const places = [];
  for (const p of raw) {
    if (!p || typeof p !== 'object') continue;
    const id = text(p.id);
    const name = text(p.displayName?.text);
    const latitude = number(p.location?.latitude);
    const longitude = number(p.location?.longitude);
    if (!id || !name || latitude === undefined || longitude === undefined) continue;
    if (p.businessStatus !== undefined && p.businessStatus !== 'OPERATIONAL') continue;
    const hours = p.currentOpeningHours ?? {};
    places.push({
      id,
      name,
      latitude,
      longitude,
      address: text(p.shortFormattedAddress),
      rating: number(p.rating),
      ratingCount: count(p.userRatingCount),
      isOpen: typeof hours.openNow === 'boolean' ? hours.openNow : undefined,
      closesAt: time(hours.nextCloseTime),
      opensAt: time(hours.nextOpenTime),
      type: text(p.primaryType),
      types: Array.isArray(p.types) ? p.types.filter((t) => text(t)) : undefined,
      googleMapsUri: text(p.googleMapsUri),
      attributions: attributionsOf(p.attributions),
    });
  }
  return { places, returned: raw.length, more: Boolean(text(answer?.nextPageToken)) };
}

// A route answer: whole seconds and metres, or null when Google found no route.
// Google leaves distanceMeters out when it's 0.
export function trimRoute(answer) {
  const route = Array.isArray(answer?.routes) ? answer.routes[0] : undefined;
  const m = typeof route?.duration === 'string' ? /^(\d+)(?:\.\d+)?s$/.exec(route.duration) : null;
  if (!m) return null;
  const metres = route.distanceMeters ?? 0;
  if (!Number.isSafeInteger(metres) || metres < 0) return null;
  return { seconds: Math.round(Number(route.duration.slice(0, -1))), metres };
}
