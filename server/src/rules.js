// The harbour's numbers. The riding light's 3 hours is the owner's call; every
// other value is a default from docs/social.md ("Numbers") that he can change.

export const RULES = Object.freeze({
  // Counts for strangers
  countFloor: 3, // nothing below three people
  severalFrom: 6, // 3–5 "a few" / "some", 6+ "several"
  delayMin: 300, // a person joins the count, and leaves it, a random
  delayMax: 1200, //   5–20 minutes after the event
  step: 600, // answers change every 10 minutes (UTC-aligned)
  cacheGrace: 60, // a square's answer is cached until the next step + 60 s

  // Expiry caps per write, whatever the phone asks for
  underWayCap: 60 * 60,
  anchoredCap: 3 * 60 * 60,
  ridingLight: 3 * 60 * 60, // the owner's: the light lowers itself after 3 hours
  tokenTtl: 14 * 60 * 60,

  // Limits
  tokensPerDay: 3, // per install, per UTC day
  writesPerHour: 12, // per handle; deletes are exempt
  writesPerHandle: 40,
  slotsPerHandle: 10, // bring-aboard slots opened or asked
  reportsPerHandle: 5,
  looksPerMinute: 6, // per handle, in the isolate's memory only
  pollsPerMinute: 30, // GET /v1/hail/{slot}, per handle, memory only
  openPerMinute: 20, // install, challenge and attest, per IP, memory only

  // Sizes
  maxBody: 16 * 1024,
  maxBox: 400,
  maxSquares: 4,
  maxTags: 24,
  maxNotes: 24,
  maxLookSlots: 2,
  slotTtls: [300, 900], // a code; a link
  reportText: 2000,
  replyTo: 254,

  // Proof
  timeWindow: 300, // a signed time within 5 minutes of the server's clock
  challengeTtl: 300,

  // Keeping
  saltHour: 12, // the salt that hides installs in device rows turns at 12:00 UTC
  reportDays: 90,
  installDays: 180,
});

// Charts: the Worker's Google calls (src/charts.js, docs/google.md). Every value
// is Claude's default from docs/google.md's leans, the owner's to change.
export const CHARTS = Object.freeze({
  // Per phone (its night's charts ID), strict, in D1. Sounds and times share them.
  perMinute: 10,
  perNight: 120, // the night turns with the salt, at 12:00 UTC
  // Soft global caps per Google day (midnight Pacific, when Google's daily
  // quotas reset), under the project's hard quotas. CHARTS_SEARCHES_A_DAY and
  // CHARTS_ROUTES_A_DAY override them.
  searchesADay: 250, // under the TestFlight lean of 300 Text Searches a day
  routesADay: 300, // inside the Routes API's 10,000 free a month
  googleZone: 'America/Los_Angeles',

  // The search. Which type or query finds pubs best is still to be tested
  // (docs/google.md, section 6): this is the one place it's set.
  search: Object.freeze({ textQuery: 'pub', includedType: 'pub', strictTypeFiltering: false }),
  pageSize: 20,

  // A chart square is a Web Mercator tile, "z/x/y", from zoom 10 (about 22 km
  // a side at Edinburgh) to 17 (about 170 m, near the survey's finest 156 m).
  minZoom: 10,
  maxZoom: 17,
  // A times origin is in whole thousandths of a degree (about 60–110 m).
  originStep: 1000,

  timeout: 8, // seconds to wait for Google
  retryMinute: 60, // after Google's per-minute quota
  retryFailed: 30, // after Google failed some other way
});

export const STATE = Object.freeze({ dark: 0, underWay: 1, anchored: 2 });

// The crons in wrangler.toml. Two of the free plan's five.
export const CRON_SWEEP = '*/10 * * * *';
export const CRON_NOON = '0 12 * * *';
