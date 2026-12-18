# Going out together: the harbour

The build spec for the harbour. Written 11 December 2026 as a proposal and revised the same evening to the owner's decisions (`docs/decisions.md`). The core rules (H1) and the server code (H2) are written and tested, and the app's screens (H3) are built (commit `405ee86`, first built in CI run 48955551347; `docs/log.md`); Declared Age Range, App Attest and universal links are H5's. Nothing is deployed ("Build order"). The API between the app and the server is in `docs/harbour-api.md`. It isn't legal advice: a lawyer checks the Apple and law sections before anything ships.

Where the owner has decided, this follows him: build it; rounded counts for strangers; an opt-in nightly callsign you can change or keep; crew added by matching three words on both phones, with no wait; the riding light lowering itself after 3 hours; Cloudflare's free plan on a domain he buys later; iOS 18 (since raised to iOS 26, `docs/decisions.md`); performance and quality first. Every other number, timer and limit is a default he can loosen, tighten or drop. The table under "Numbers" says which is which.

The owner wants social features that are tasteful, opt-in and within the App Store's rules: seeing who else is heading to a pub or already anchored there, dropping an anchor, and being findable if you choose. In his words: "Users can choose to drop an anchor at the pub, and other users can find them if they want to." He wants it cost-efficient "for map data and everything else", "the app performance and the quality features prioritized", and "the best blend of social features, marketing features, interesting and fun to use, and safety limits blended perfectly in a good balance". It shouldn't push anyone toward drinking. Racing and buying rounds are dropped. Its words follow `CLAUDE.md`'s design rules and the voice of the keepsakes.

## The short of it

- **The harbour** is a separate, opt-in layer. A night starts dark. You choose to show yourself as **under way** to a pub or **at anchor** at one, and you go dark at 06:00, on leaving the pub, or when you say so.
- **Two circles.** Your **crew**, friends you bring aboard by matching three words on both phones, see your pub and can steer for it. **Everyone else who has joined** sees only rounded counts per pub ("a few at anchor · some heading in"), from three people up. No names, profiles or messages.
- **Being found, by choice.** At anchor you can raise a **riding light**, "Room at our table", which lowers itself after 3 hours. Others in the harbour see "a riding light" at that pub once three or more are anchored there. Laid face up on the table, the phone shows the compass with its lamp turned up, so people who come in can find the table.
- **A callsign, if you want one.** Off until you turn it on. Then each night offers a new two-word callsign from a curated list, like "Grey Fulmar". You can draw another, or keep one from night to night. Crew see it beside the name they know you by. Strangers see it only on your phone's stand view, in the room.
- **No position leaves the phone,** only the pub you chose. Reading counts asks for 5.5 km map squares, never for pubs, and "Seen by: crew only" (the starting setting) keeps your pub from the server.
- **The server** is a Cloudflare Worker with a D1 database, on the free plan, on the owner's domain. The code lives in `server/`, and nothing is deployed until he has the domain and says so. It answers counts only: rounded, delayed and cached per map square for 10 minutes.
- **Cost:** free up to about 1,300 active users a night, where D1's 100,000 rows written a day run out. The $5-a-month plan carries about 13,000 a night on average, and about $0.00008 a user-night past that. No extra map requests.
- **iOS 26** is the app's minimum since 15 December (the owner's floor is the iPhone 11; it was iOS 18, for Apple Place IDs). Apple Place IDs and Declared Age Range are on every phone the app runs on.
- **Fast:** nothing runs in the background, a look is one small request, most looks are answered from the server's cache, and the stand view draws only when something changes.
- **Fun, and seen:** the lit lantern, the callsign and the stand view's glowing compass on a pub table are the harbour's most visible moments. A bring-aboard link opens a one-page invitation to the App Store for a friend without the app. The Rendezvous card shares a pub with friends and needs no server.

## Words

Six words carry the harbour: **harbour, under way, at anchor, dark, crew, riding light.** Around them are plain verbs for buttons and lines: drop anchor, weigh anchor, bound for (always with a pub), heading in (others, in counts), steer for, bring aboard, go dark, moving on. The one name the harbour gives out is a **callsign**. Consent, safety and deletion copy is plain English.

- **Under way** is COLREGs' opposite of at anchor (Rule 3(i)). "Bound" alone can read as tied up.
- **Riding light** is the anchor light (Merriam-Webster; COLREGs Rule 30). Here it means "Room at our table". "How the harbour works" tells where it came from: the signal book's flag K, "I wish to communicate with you".
- **Moving on**, crew only, is flag P, the Blue Peter ("all persons should report on board as the vessel is about to proceed to sea"). It isn't called Blue Peter, because British users would think of the BBC programme.
- **Bring aboard**, not "sign on", which in Britain means claiming unemployment benefit.
- **Callsign**, one word: a station's radio name. Here it's two words from curated lists, with no digits.
- **Counts:** anchored "a few" (3–5) and "several" (6+); heading in "some" (3–5) and "several" (6+); under three, "nothing to report". Never a digit, and never "busy", "packed" or "lively".
- The harbour's own copy describes rather than invites: nothing says "join them" or "head over", and nothing mentions drink. The riding light is the invitation, and only its owner raises it.

## Where it lives

- **The header lantern.** Once you've joined, a round button left of the gear: a ship's lantern with its bail and ribbed globe, unlit while you're dark and lit while anyone can see you. Tap for the harbour sheet.
- **The plate's harbour row.** One engraved row at the plate's foot, always present once joined so the plate keeps one height. Left: "⚓ A FEW AT ANCHOR", or "CREW AT ANCHOR" when crew are there (never a name or callsign). Right: "SOME HEADING IN" and an engraved riding light when the pub shows one. Under three: "NOTHING TO REPORT". Offline: "NO WORD FROM THE HARBOUR". It pages with the plate. At xxLarge and up, the right side wraps under the left.
- **At the door.** "Drop anchor" beside "Log arrival", once the arrival gate passes (a fresh fix within 60 m). Logging is private and anchoring is showing; neither prompts the other. Through xxxLarge it sits beside Log arrival (words only where the marks don't fit, shrinking to at most 80% to stay on one line). At accessibility sizes it sits under Log arrival in the compact ghost style. There, once the harbour is active, the room under the plate opens on arrival and is held until a fresh fix puts you more than 120 m from that pub, a less certain fix than 65 m only once its whole circle of accuracy does (`ServiceRules.keepsArrivalRoom`); away from a pub it's the dial's. These are Claude's defaults.
- **The harbour sheet.** The counts at the plate's pub; your crew (your own label for each, their callsign if they have one, their state, Steer for, Bring aboard…); and You: the three-position brass switch Dark · Under way · At anchor with its standing line, Seen by (crew only, or crew and harbour), Riding light (at anchor only, lowers itself after 3 hours), Moving on (crew only, 30 minutes) and, with callsigns on, tonight's callsign with "New callsign". Every switch is in the board's brass. The footer points to Messages' Check In for getting home.
- **The stand view.** With the riding light up, laying the phone face up and still for 3 seconds shows the compass from above with the lamp turned up, the chrome put away, and the plate reading "Room at our table", with your callsign above it if you have one ("GREY FULMAR"). Lifting it returns to the compass. The screen stays awake only here, and never past the light's 3 hours. While the phone lies still, the view draws at the display's lowest rate, and only when something moves: the needle, the sky or the light's state. This is also one of the "stand" options for the Lock Screen and home-screen piece the owner asked for (`plan.md`), with no harbour data in any widget.
- **Joining.** An order card from Settings → Harbour → Join, never by itself: four plain facts, an 18+ switch that starts off, and a consent line. The app also asks Apple's Declared Age Range, and refuses an under-18 range.
- **Bringing aboard.** In person by default: a code good for 5 minutes, scanned in Binnacle. Both phones then show the same three words ("GALE · OAR · TIDE"). When they match and both people tap Bring aboard, you're crew, at any hour. Your friend's phone prefills the name you offered, and they can change it. A one-time link works too, with its key in the fragment and the words read on a call. On a phone without Binnacle, the link opens a one-page invitation to the App Store.
- **Settings → Harbour.** Your name for new crew (offered once, at bring-aboard), Callsign (Off · New each night · Kept), Crew (with "aboard since" dates, newest first, Remove and Report), Seen by, Go dark now, Report a problem, How the harbour works, a labelled Demo harbour switch, and Leave the harbour.
- **Not on the board.** The board is the instrument's, and on the SE a third section wouldn't fit.

Mock-ups of every screen at 402 and 375 points were made on 11 December, before the callsign and the 3-hour light. If they're added to the repo, they belong in `design/harbour/`.

## The callsign

The owner: an opt-in nightly callsign, and "You can change your name or choose to keep the same one going on."

- **Off until you turn it on,** in Settings → Harbour or the sheet's You section.
- **Drawn on the phone,** at random, the first time it's needed after 06:00: when you first show yourself that night, or open the sheet. It's a qualifier and a name from two curated lists in BinnacleCore, 64 of each, so 4,096 callsigns: "Grey Fulmar", "Steady Solan", "Northern Tystie". A person reads the lists for slang in English and Scots. They hold no digits, drink, bodies, nationalities or insults, and nobody can type a callsign.
- **"New callsign"** draws another at any time.
- **New each night or kept.** "New each night" is where it starts. "Kept" carries the same callsign past 06:00 until you draw another or turn it off. The Kept setting carries one line: "Anyone who saw your stand view may know it again."
- **Not tied to anything.** It's drawn at random, never from a key or handle, so it says nothing about who you are. Two people can share one; two lights in one room share a callsign about once in 4,096.
- **Who sees it:** you; your crew, beside their name for you, inside the sealed note; and anyone in the room, on your stand view while the riding light is up.
- **Never through the server, and never in counts.** This is Claude's default, not the owner's call; sending it with the riding light would be one more field in the write and in the counts. Counts stay words. A riding light in another phone's sheet or plate reads "a riding light", with no callsign. The reasons:
  1. Sent to strangers, a callsign becomes a name tied to a named pub and a time, readable by anyone in the harbour across a 5.5 km square. Kept from night to night, it links nights. Presence at a venue with a stable name that someone can collect is the pattern behind Girls Around Me and the Untappd histories, and the counts-only design is there to avoid it.
  2. Strangers don't need it to find you. "A riding light" at the pub brings someone in, and in the room the stand view's callsign tells two tables apart and gives them a first word: "Grey Fulmar?"
  3. It costs the server nothing: no rows, no moderation, and no share of the free plan's writes.

## States and timers

- One state per person: dark, under way to a pub, or at anchor at one, plus the riding light and Moving on.
- Under way lapses after 45 minutes and at anchor after 2 hours. Opening the app near the pub, or keeping it open there (the stand view), renews an anchor once under an hour is left, so about once an hour. A renewal costs the server one row. A fresh fix more than 150 m away weighs it.
- The riding light lowers itself 3 hours after it goes up, and sooner if the anchor ends. Raising it again starts a new 3 hours. Moving on lasts 30 minutes. Nothing outlasts 06:00 local.
- The server caps these whatever the phone says: under way 60 minutes and anchored 3 hours from each write, the riding light at most 3 hours from each write (the phone sends when its light lowers, so a write that arrives late can't stretch it), and a token 14 hours.
- A state that lapses stays in the counts for a random 5–20 minutes past its end, the same as one that's ended by hand, so a lapse doesn't show the moment someone stopped renewing.
- Nothing runs in the background.

### Numbers

| What | Value | Whose |
|---|---|---|
| The riding light lowers itself | after 3 hours | owner |
| What strangers see | rounded counts in words, and the riding light | owner |
| Callsign | opt-in; offered each night; redrawn at will; kept if you choose | owner |
| Bringing aboard | three matching words on both phones; no wait | owner |
| Minimum iOS | 18 | owner |
| Server | Cloudflare's free plan, on the owner's domain | owner |
| Counts start at | 3 people | default |
| Bucket edges | 3–5 "a few" or "some", 6+ "several" | default |
| Count delays | a random 5–20 minutes after arriving and after leaving | default |
| Count step | 10 minutes | default |
| Map square | Web Mercator zoom 12 (about 5.5 km at 56° N), at most 4 per look | default |
| Under way | 45 minutes (server cap 60) | default |
| At anchor | 2 hours, renewed near the pub once under an hour is left (server cap 3 hours a write) | default |
| Arrival gate; automatic weigh | 60 m, the logbook's; 150 m plus the fix's accuracy | default |
| Moving on | 30 minutes | default |
| End of the night | 06:00 local (`ServiceRules`) | default |
| Who sees a riding light | harbour members reading that square, with 3 or more anchored there | default |
| Seen by, on joining | crew only | default |
| Crew | at most 24 | default |
| Code; link | 5 minutes; 15 minutes, one use | default |
| Writes | 12 an hour, 40 a night | default |
| Looks | with crew every 90–150 s at random (210–270 s in Low Power Mode); otherwise, or after 3 looks with no crew showing, once per 10-minute step | default |
| Sweeps | every 10 minutes (every 30 would cut the server's reads by two thirds, and keep lapsed rows up to 30 minutes) | default |
| Token | 14 hours; 3 a day per phone | default |
| Stand view | face up and still for 3 s | default |
| Callsign lists | 64 qualifiers × 64 names | default |
| Offered name | 1–20 characters | default |
| Reports | kept 90 days, answered within 48 hours | default |

## Who sees what

| What | Your crew | Others in the harbour | Our server |
|---|---|---|---|
| Your name | the name you offered when you came aboard, unless they relabel you | never | never (sealed in the bring-aboard exchange) |
| Your callsign | yes, beside their name for you | only on your phone in the room, while your riding light is up | never (sealed) |
| Under way to, or at anchor at, pub X | yes, with Steer for | only inside a count of three or more, if seen by the harbour | the pub's ID and map square, only if seen by the harbour |
| Riding light | yes | "a riding light" at that pub, with three or more anchored there | a time on the row |
| Moving on | yes | no | no (sealed) |
| Dark | "Dark", the same as staying in | nothing | nothing |
| The area you're looking at | | | the 1–4 map squares round the plate's pubs; not stored |
| Your position, distance, route, arrival time | never | never | never |
| Last night | | | nothing kept past 06:00 |

Every stranger-facing count starts at three, counts a person from a random 5–20 minutes after they arrive until a random 5–20 minutes after they leave, and changes every 10 minutes. The logbook, pins, share cards and widgets carry nothing from the harbour.

## Rules for BinnacleCore

These go in `BinnacleCore/Sources/BinnacleCore/Harbour*.swift` with tests, platform-free; CryptoKit is injected. They describe what the code does, not limits the owner set: every number is a default unless the table above marks it as his. In brief:

1. A write encodes only state, riding light, Seen by, expiry, sealed notes and tags to drop, plus the place key and the pub's map square when seen by the harbour. No coordinate, distance, bearing, speed, accuracy or time beyond expiry.
2. Map squares (Web Mercator zoom 12) come from pubs, never from a fix, and a look asks for at most four. A look never carries a place key.
3. Expiries as above: under way 45 minutes, anchored 2 hours, riding light 3 hours, Moving on 30 minutes, none past 06:00, tested across both UK clock changes.
4. Anchoring needs `ServiceRules.arrival`; a stale or approximate fix can't anchor, weigh or renew.
5. Counts decode only as words (`nothing | few | several`, `nothing | some | several`) plus a riding-light flag; integers are rejected, and no harbour type holds a count of people.
6. Copy: no digits in stranger tallies, no crew names or callsigns on the plate, none of the inviting or drinking words above, and a VoiceOver sentence for every state.
7. The needle ignores the harbour: the pick has no harbour input.
8. Looks only while the scene is active: every 90–150 s at random with crew (210–270 s in Low Power Mode), otherwise once per 10-minute step.
9. At most 12 writes an hour and 40 a night, and 24 crew.
10. Crew tags change at noon local, and readers ask only for the current night's. Each phone works out the night in its own time zone, so crew in different zones see each other only while both clocks are past noon on the same date. From London and New York, that's all evening on both sides, but not between 12:00 and 17:00 in London. Crew in different zones can't steer for each other's pub anyway, so this is the default. If travelling crews turn out to matter, the pair can agree a zone at bring-aboard and seal it with their keys.
11. Sealed notes hold state, pub, pub coordinate, riding light, Moving on, expiry and the callsign as list indices. No person's name and no free text. They're padded to 256 bytes. The pub's name rides along so crew can see where you are without a lookup. A reader checks it: letters, digits (4 at most), marks and a little punctuation, at most 60 characters, with no `/` or `:`, so it can't carry a link. Where the app can look the Place ID up, it shows Apple's own name for it (`CrewNote.pub(lookedUp:)`, for H3).
12. Removal drops the friend's tag at once and tells no one. Leaving clears everything and puts the harbour behind consent again.
13. No request of any kind before consent, and consent needs the age confirmation.
14. Bringing aboard completes when both phones show the same three words and both people tap Bring aboard, at any hour. "Not them" on either phone ends it on both.
15. Callsigns: off on joining; drawn at random from the core's lists, never from a key; stored as a list version and two indices; "Kept" carries one past 06:00, otherwise the first draw after 06:00 replaces it; never in a write's clear fields or a look.
16. The stand view starts only with the riding light up, the phone face up and still; the idle timer is off only there and never past the light's expiry.
17. The demo harbour comes only from `-harbour demo` or its labelled switch, is marked DEMO, and makes no requests.

## The server

`server/` in the repo: plain JavaScript for Cloudflare Workers, WebCrypto, no runtime packages, and tests with Node's built-in runner (`node --test`). Wrangler is only a deploy tool, used when the owner says so. It runs on Cloudflare's free plan on `harbour.<domain>` once he has bought the domain. The Workers Cache API works on custom domains [Cache API], and links and the contact address need the domain too.

**D1, not KV.** Both are on the free plan. The harbour writes about 75 rows per active user per night and counts rows per map square.

- **KV** allows 1,000 writes and 1,000 deletes a day on the free plan [KV pricing], one write a second to the same key [KV limits], and changes "may take up to 60 seconds or more to be visible in other global network locations" [How KV works]. It has no queries or atomic updates, so counting would mean a key per pub, read and summed by the Worker. The free writes would carry about 20 users a night.
- **D1** allows 5 million rows read and 100,000 rows written a day, 5 GB in all and 500 MB a database [D1 pricing; D1 limits]. It's SQL with indexes and `batch()`, so a square's counts are one indexed query, and the expiry sweeps are plain deletes.
- So D1, and no KV. Durable Objects with SQLite storage are also on the free plan, with the same row allowances and 100,000 requests a day [DO pricing]; they're the path for busy areas later.

**The free plan's limits** that shape the code (read 11 December 2026):

| Limit | Free plan | Source |
|---|---|---|
| Worker requests | 100,000 a day. Past that, Cloudflare returns Error 1027, or bypasses the Worker if the route fails open; the route fails closed | [Workers limits] |
| CPU | 10 ms per request | [Workers limits] |
| D1 rows read; written | 5 million; 100,000 a day. Past either, "you will not be able to run queries against D1" until the reset | [D1 pricing] |
| D1 index writes | "Indexes will add an additional written row when writes include the indexed column"; deletes count as writes | [D1 pricing] |
| D1 queries per request | 50 | [D1 limits] |
| D1 size | 500 MB a database, 10 databases | [D1 limits] |
| Cron Triggers | 5 per account | [Workers limits] |
| Reset | 00:00 UTC | [D1 pricing] |
| WAF rate limiting | 1 rule, counted by IP over 10 s | [WAF rate limiting] |
| Static assets | "free and unlimited" | [Static assets] |
| Cached answers | still count as Worker requests, since the Worker runs before the cache; they save D1 reads and CPU | [Workers pricing] |

**Built to those limits:**

- One request per look: map squares, crew notes and bring-aboard replies together.
- Answers per map square per 10-minute step are cached with the Cache API, so D1 is read about once per square, per step, per Cloudflare location.
- Tables are `WITHOUT ROWID`, the only secondary indexes are on map squares, and renewals touch no indexed column, because each index entry written counts as a row.
- The bring-aboard landing page and `apple-app-site-association` are static assets, which don't invoke the Worker.
- When D1 runs out, the app reads "No word from the harbour" until 00:00 UTC (01:00 in a UK summer), keeps its own state, and sends it again after. Cloudflare's own page for spent requests holds it off an hour at a time, since a page isn't the harbour's word. Phones come back spread over 5 minutes, not all at once.
- Two of the five Cron Triggers: a sweep every 10 minutes and a noon (UTC) clear-out.

**What it holds:**

- **Moorings:** one row per live handle (random, from the day's token): state, riding light time, a `counts_from` set 5–20 minutes ahead at random, a `counts_until` 5–20 minutes past its expiry, the expiry and the handle's write counts. Only when seen by the harbour does the row carry the pub's Place ID and map square. A state that's ended by hand leaves an anonymous `wake` row, with no handle, counted for another random 5–20 minutes.
- **Answers** are per map square per 10-minute step: buckets and the riding-light flag for places with three or more, nothing for the rest. The flag needs three live anchored states, not wakes or lapsed ones.
- **Notes** are keyed by tag, served only for an exact tag and only while their writer's state is live, and replaced or deleted only by their writer. A tag someone else is squatting is skipped, never a reason to refuse your write.
- **One live handle per device:** a new token for the same device ends the old handle. The rows that link a device to its handle last only as long as its token, and the salt that hides the device in them is replaced, and the old one deleted, at 12:00 UTC. The salt limits the link to the token's life; it doesn't hide it from whoever can read D1 meanwhile (the owner, Cloudflare, or a break-in), who can recompute it for an install ID they hold.
- **Nothing identifying in the tables:** no IP address, user agent or key ID beside any mooring, note or report. Workers logs are off and request bodies are never logged. Reports keep a category, text, an optional reply address and a date, for 90 days.
- **Where:** the database is created with the location hint `weur` (Western Europe), near UK users [D1 location]. D1's `eu` jurisdiction is an option for the lawyer to weigh.

**Proving it's the app.** App Attest ties a key to the app's team ID and bundle ID, and neither exists until the Developer Program and the real bundle ID. So the starter build registers a per-install key (P-256, in the Secure Enclave) and signs each day's token request with it. That proves only that a caller holds a key, not that it's Binnacle on an iPhone. The edge's rate limit, one live handle per key, 3 tokens a day, buckets that top out at "several" and a needle that never reads counts keep the damage small. App Attest replaces the install key once the team ID exists, and is required from the first public build (a default). `docs/harbour-api.md` has both paths.

**Cost per active user per night.** Assumed: 6 openings, 20 minutes on screen, a crew of 4, 6 state changes and 2 renewals, seen by the harbour, then going dark. That's about 25 requests, 75 rows written and roughly 650 rows read. The crew notes are a third of the writes; wakes, index entries and the deletes that clear the night away (D1 counts deletes as writes) are most of the rest. The sweeps' scans every 10 minutes are about 450 of the reads. The writes were counted in a simulated night against the tests' SQLite; the reads are worked out (`docs/harbour-api.md`, "What each call costs"). The free plan's 100,000 rows written a day carry about 1,300 user-nights. Its requests would carry about 4,000, and its reads about 7,500. A UK night spans two UTC days, so the reset falls mid-night: past the limit, the harbour goes quiet until 00:00 UTC and then picks up again.

**Moving to the paid plan.** Upgrade the account to Workers Paid in the dashboard: $5 a month [Workers pricing]. The code, database, bindings and domain don't change. Daily limits become monthly included amounts: 10 million requests, 30 million CPU milliseconds, 25 billion rows read and 50 million rows written. CPU per request goes to 30 s by default, and D1 queries per request to 1,000 [Workers limits; D1 limits]. Set a spending limit at the same time; it can "block new invocations at a spending threshold" [Workers pricing]. On the paid plan, $5 carries about 400,000 user-nights a month (about 13,000 a night), where the requests run out first. Past the included amounts, a user-night costs about $0.00008, mostly in D1 writes ($1.00 per million rows), or about $0.80 per 10,000. The default trigger for moving: D1's rows written passing about 70,000 in a UTC day, or the harbour opening beyond a friends' TestFlight, whichever comes first. Past tens of thousands a night, busy areas move to a Durable Object per zoom-10 square.

**Map data:** nothing extra. Place IDs come with the survey's `MKMapItem`s on iOS 18. Map squares are computed on the phone. Steer for uses the pub coordinate inside the crew note, and no map is drawn. With Google Places as the source, each plate pub needs one free Apple search to find its Place ID.

**CloudKit** was the alternative: no server, but counting, delays and thresholds would run on the client, and each record probably carries a stable creator ID that other users can read (unverified). The counts belong on our server.

## Safety

- **Strangers** never see a person. They get no names, callsigns or digits, nothing below three, random delays both ways and 10-minute steps, and reading reveals only an area. Handles and tags rotate daily.
- **Someone you know** can only become crew through a code or link whose three words match on both phones. The crew list shows your own labels and "aboard since" dates, newest first; Remove is quiet, Go dark now hides you at once, and Leave wipes everything.
- **Crew added on the night.** With no wait (the owner's decision), someone met through the riding light can be brought aboard at the table and see your pub on later nights until you remove them. The dated list is how you'd spot them, and removing them is quiet.
- **Harassment:** there's no free text between people. A name is offered once and then relabelled by the other side, and callsigns come only from the curated lists.
- **The riding light** is the main remaining risk, by design. Someone you'd rather not meet can walk in and look for the lamp. Against that: it's your choice each time, at anchor only, lowers itself after 3 hours, shows only where three or more are anchored (so it can't mark a lone person or lure someone to an empty pub), and never says who. Its callsign is seen only in the room. The three must be anchored there now: someone's earlier comings and goings, still in the counts for a few minutes, don't count toward it. That holds against honest phones. Someone running three keys with faked anchors could still light an empty pub in the starter build; App Attest makes that much harder (below).
- **A kept callsign** can be recognised on another night by anyone who saw your stand view. Kept says so, and "New each night" is where it starts.
- **Coercion:** someone with your unlocked phone can add themselves, at any hour. The dated list is how you'd notice.
- **Under-18s:** the app is rated 18+, asks age at every join, and uses Declared Age Range. There's no stranger contact, and a report category covers it. Self-declaration can be a lie.
- **Count manipulation:** in the starter build, a script with keys of its own can add rows, up to the edge's rate limit and one handle per key; App Attest closes most of that. GPS can be faked, so a fake anchor is possible, and the needle never reads counts.
- **A crew member's note** can only hold what the app puts there. A modified app could write a pub name of its own, so readers accept only a short name in letters, digits and a little punctuation, with no links, and the app shows Apple's name for the Place ID where it can.

## Apple and the law

Each constraint once, with its source:

- **App Review Guidelines** (16 October 2026):
  - **1.2:** apps where users contribute content need "A method for filtering objectionable material", reporting "and timely responses", "The ability to block abusive users" and "Published contact information". Here: names are filtered and callsigns curated, Report a problem goes to a person, Remove from crew is the block, and the contact address is published. Apps "used primarily for … random or anonymous chat" don't belong, so there are no messages.
  - **1.1.4:** no hookup framing, so no profiles or matching, and "Room at our table" is a group's word.
  - **1.4.3–1.4.5:** nothing that encourages excessive drinking, and no challenges or races.
  - **2.3.1:** no hidden features, so the demo is a labelled switch.
  - **5.1.1:** a privacy policy, separate consent that can be withdrawn, and deletion in the app (Leave the harbour).
  - **5.1.2:** nothing that helps identify anonymous users.
  - **5.1.5:** consent before using location.
  - Declare user-generated content and shared location for the age rating. The alcohol references already set 18+.
- **Online Safety Act 2023:** with the harbour, Binnacle is very likely a user-to-user service (ss.3, 236).
  - Before launch: an illegal-content risk assessment (s.9) covering stalking, harassment and grooming, and a children's access assessment (ss.35–36).
  - Ofcom presumes children get past self-declared age, so plan for a children's risk assessment.
- **UK GDPR:** a DPIA (the ICO lists tracking geolocation as a trigger) and consent as the lawful basis. Processors are Cloudflare and Apple. Retention: until 06:00, with reports kept 90 days. The ICO data-protection fee is £52 a year for the smallest tier.
- **Licensing (Scotland) Act 2005:** the harbour holds no drinks promotions.

## Not in the harbour

- Racing and buying rounds.
- Money or offers of any kind.
- Live positions, distances or arrival times of people, and maps or lists of people.
- Chat or any free text.
- Profiles, discovery of strangers, and callsigns sent to strangers through the server.
- Rankings of pubs by crowd, or "busy" labels.
- Notifications and background location.
- History of any kind.
- Harbour data on widgets or the Lock Screen.
- Pins or rank for going out together.

## Also possible, with no server: the Rendezvous card

A share card in the keepsakes' style that names a pub and its street, sent by you through the share sheet to friends you pick, with an optional link that opens Binnacle with the needle on that pub. It carries nothing about you, needs no server or moderation, and can ship before or without the harbour.

Built (17 December 2026) and rebuilt with the share cards (18 December). It carries no serial: its sign-off reads "Binnacle", where the keepsakes' read "Binnacle · No. 0417", and the compass on it shows BINNACLE and a small engraved star on its bezel in place of the number, in new brass (patina 0). A serial is the same on everything one person shares, so on a card sent to friends it would tie that card to everything else they've shared; the keepsakes keep theirs, as a medal is named on its rim. The card names the pub, its street and town, and Google's credit for a Google pub, and nothing else (`Rendezvous` in the core, whose test checks no serial is printed). Claude's default: the owner can put the serial back.

## Build order

1. **H0, decisions and paperwork:** the owner's decisions (11 December); the Developer Program, bundle ID and domain (the owner, later); the lawyer's documents.
2. **H1, the core rules and tests** on Linux (`Harbour*.swift`). Built 11 December: states and timers, counts, callsigns, crew words and notes, the API's bodies, the refresh schedule and every line of copy, with tests. Not wired into the app yet.
3. **H2, the server code** with `node --test` tests. Written 11 December (`server/`): every call in `docs/harbour-api.md`, the D1 schema, the crons, App Attest verification, the bring-aboard landing page and a `wrangler.toml` template, with 101 tests, and a wire fixture the core's tests check too. `server/README.md` has the deploy steps, the free plan's limits and when to move to the $5 plan. Deployed, to a staging subdomain first, only once the owner has the domain and says so.
4. **H3, crew:** the iOS 18 target, the lantern, joining, bringing aboard, the sheet's crew and You sections, callsigns, Settings → Harbour, and the demo.
5. **H4, the counts and the riding light together:** the plate row, Drop anchor, the stand view and their CI shots.
6. **H5, launch readiness:** App Attest, reports, tuning, safety drills on two or three phones, the App Store answers, and a friends-only TestFlight.

## Decided, and still open

Decided by the owner on 11 December: build the harbour; rounded counts for strangers; the opt-in nightly callsign, changed or kept; crew by three matching words, with no wait; the riding light lowering itself after 3 hours; Cloudflare's free plan on his own domain; iOS 18; performance and quality first.

Taken from the proposal as build defaults, his to change: who sees a riding light (harbour members reading that square, with three or more anchored there; the narrower choice is only people anchored at the same pub); counts in words from three, with random delays; links as well as in person; "Seen by" starting at crew only; the plate row; the words above.

Still open:

1. Who reads reports, and how fast. The default is within 48 hours.
2. The domain, the Developer Program and the bundle ID (the owner, later).
3. The lawyer's documents and the ICO fee.
4. When to move to the paid plan. The default is above.

## Not verified

- **Cloudflare:** how D1 counts writes to a `WITHOUT ROWID` primary key and a partial index, and rows read by scans and key lookups; whether the Cache API works on the free plan (its page mentions custom domains, not plans) and whether its calls count toward a request's 50 subrequests; whether cron runs count as requests (the sweeps would use 144 a day); whether the Rate Limiting binding is on the free plan; how far logging can be turned off; whether verifying an App Attest attestation fits in 10 ms of CPU.
- **CloudKit:** whether creator IDs are readable.
- **App Attest:** which devices support it, and the effort to verify it in a Worker.
- **iOS:** whether universal links keep their fragment; the stand view's battery cost over 3 hours, and how well it detects face up.
- **App Store:** the privacy-label and age-rating judgments, and export compliance for the crew notes' encryption.
- **Google:** matching Google pubs to Apple Place IDs.
- **Law:** everything in the law section, which is a reading of the Act and search summaries of Ofcom's and the ICO's pages.
- **Measurements:** the cost model's usage assumptions, and its reads, which are worked out rather than measured.

## Sources

- App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- Age ratings: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/
- Apple Place IDs: https://developer.apple.com/documentation/mapkit/identifying-unique-locations-with-place-ids
- App Attest: https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity ; https://developer.apple.com/documentation/devicecheck/validating-apps-that-connect-to-your-server
- Declared Age Range: https://developer.apple.com/documentation/declaredagerange
- TN3162: https://developer.apple.com/documentation/technotes/tn3162-understanding-cloudkit-throttles
- iOS 18 devices: https://www.macrumors.com/2024/06/10/ios-18-compatible-with-these-iphone-models/
- iOS 26 devices: https://www.macrumors.com/2025/06/10/ios-26-compatible-iphones-list ; iOS 27 keeps them: https://appleinsider.com/articles/26/06/08/ios-27-keeps-iphone-11-and-newer-compatibility
- Cloudflare, read 11 December 2026:
  - [Workers pricing] https://developers.cloudflare.com/workers/platform/pricing/
  - [Workers limits] https://developers.cloudflare.com/workers/platform/limits/
  - [D1 pricing] https://developers.cloudflare.com/d1/platform/pricing/
  - [D1 limits] https://developers.cloudflare.com/d1/platform/limits/
  - [D1 location] https://developers.cloudflare.com/d1/configuration/data-location/
  - [KV pricing] https://developers.cloudflare.com/kv/platform/pricing/
  - [KV limits] https://developers.cloudflare.com/kv/platform/limits/
  - [How KV works] https://developers.cloudflare.com/kv/concepts/how-kv-works/
  - [DO pricing] https://developers.cloudflare.com/durable-objects/platform/pricing/
  - [Cache API] https://developers.cloudflare.com/workers/runtime-apis/cache/
  - [WAF rate limiting] https://developers.cloudflare.com/waf/rate-limiting-rules/
  - [Static assets] https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/
  - Cron Triggers: https://developers.cloudflare.com/workers/configuration/cron-triggers/
  - Rate Limiting binding: https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/
- COLREGs Rule 3: https://www.law.cornell.edu/cfr/text/33/83.03
- COLREGs Rule 30: https://ecfr.io/Title-33/Section-83.30
- Riding light: https://www.merriam-webster.com/dictionary/riding%20light
- International Code of Signals (Pub. 102): https://archive.org/details/pub-102
- "Sign on", UK sense: https://en.wiktionary.org/wiki/sign_on
- Chatty Café Scheme: https://thechattycafescheme.co.uk/about-us/what-we-do/
- Online Safety Act 2023: https://www.legislation.gov.uk/ukpga/2023/50/
- ICO fee: https://www.gov.uk/government/consultations/data-protection-fee-regime-proposed-changes/outcome/data-protection-fee-regime-government-response
- GPS spoofing without a jailbreak: https://www.bitdefender.com/en-us/blog/hotforsecurity/how-to-change-location-on-iphone-5-verified-methods
- ICO, DPIA triggers: https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/accountability-and-governance/data-protection-impact-assessments-dpias/examples-of-processing-likely-to-result-in-high-risk/ (read through search summaries)
- Ofcom, age assurance: https://www.ofcom.org.uk/online-safety/protecting-children/age-assurance (read through search summaries)
- Prior art that shaped the counts-only design: Girls Around Me https://thenextweb.com/news/foursquare-bans-creepy-app-girls-around-me-for-api-violation ; Swarm Plans https://techcrunch.com/2015/03/12/swarm-launches-direct-messaging-ditches-awkward-public-plans/ ; Untappd histories https://www.bellingcat.com/news/2020/05/18/military-and-intelligence-personnel-can-be-tracked-with-the-untappd-beer-app/ ; Strava privacy zones https://www.usenix.org/conference/usenixsecurity18/presentation/hassan ; Grindr trilateration https://www.pentestpartners.com/security-blog/dating-apps-that-track-users-from-home-to-work-and-everywhere-in-between/ ; Life360 https://themarkup.org/privacy/2021/12/06/the-popular-family-safety-app-life360-is-selling-precise-location-data-on-its-tens-of-millions-of-user
