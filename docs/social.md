# Going out together: the harbour

Nothing here is built. Written 11 December 2026. It isn't legal advice: a lawyer checks the Apple and law sections before anything ships.

This is a proposal waiting on the owner. Every number, timer and limit in it (counts from three, the 90-minute riding light, the next-day confirmation for crew, how long states last) is a suggested default he can loosen, tighten or drop, not a rule.

The owner wants social features that are tasteful, opt-in and within the App Store's rules: seeing who else is heading to a pub or already anchored there, dropping an anchor, and being findable if you choose. In his words: "Users can choose to drop an anchor at the pub, and other users can find them if they want to." He also wants it cost-efficient "for map data and everything else", and it shouldn't push anyone toward drinking or toward pubs. Racing and buying rounds are dropped. This document is the design that does that. Its words follow `CLAUDE.md`'s design rules and the voice of the keepsakes.

## The short of it

- **The harbour** is a separate, opt-in layer. A night starts dark. You choose to show yourself as **under way** to a pub or **at anchor** at one, and you go dark at 06:00, on leaving the pub, or when you say so.
- **Two circles.** Your **crew**, friends you bring aboard phone to phone, see your pub and can steer for it. **Everyone else who has joined** sees only rounded counts per pub ("a few at anchor · some heading in"), from three people up. No names, profiles or messages.
- **Being found, by choice.** At anchor you can raise a **riding light**, "Room at our table". Others in the harbour see "a riding light" at that pub once three or more are anchored there. Laid face up on the table, the phone shows the compass with its lamp turned up, so people who come in can find the table.
- **No position leaves the phone,** only the pub you chose. Reading counts asks for 5.5 km map squares, never for pubs, and "Seen by: crew only" (the default) keeps your pub from the server.
- **Backend:** a small server of our own (a Cloudflare Worker with D1, on our own domain), vouched for by App Attest. It answers counts only: rounded, delayed and cached per map square for 10 minutes.
- **Cost:** free up to about 1,100 active users a night; $5 a month for about 13,000 a night on average; about $0.0001 per user-night after that. No extra map requests.
- **iOS 18** for Apple Place IDs, which runs on the same iPhones as iOS 17.

## Words

Six words carry the harbour: **harbour, under way, at anchor, dark, crew, riding light.** Around them are plain verbs for buttons and lines: drop anchor, weigh anchor, bound for (always with a pub), heading in (others, in counts), steer for, bring aboard, go dark, moving on. Consent, safety and deletion copy is plain English.

- **Under way** is COLREGs' opposite of at anchor (Rule 3(i)). "Bound" alone can read as tied up.
- **Riding light** is the anchor light (Merriam-Webster; COLREGs Rule 30). Here it means "Room at our table". "How the harbour works" tells where it came from: the signal book's flag K, "I wish to communicate with you".
- **Moving on**, crew only, is flag P, the Blue Peter ("all persons should report on board as the vessel is about to proceed to sea"). It isn't called Blue Peter, because British users would think of the BBC programme.
- **Bring aboard**, not "sign on", which in Britain means claiming unemployment benefit.
- **Counts:** anchored "a few" (3–5) and "several" (6+); heading in "some" (3–5) and "several" (6+); under three, "nothing to report". Never a digit, and never "busy", "packed" or "lively".
- The harbour describes and never invites. Nothing says "join them", "head over" or "tonight", and nothing mentions drink.

## Where it lives

- **The header lantern.** Once you've joined, a round button left of the gear: a ship's lantern with its bail and ribbed globe, unlit while you're dark and lit while anyone can see you. Tap for the harbour sheet.
- **The plate's harbour row.** One engraved row at the plate's foot, always present once joined so the plate keeps one height. Left: "⚓ A FEW AT ANCHOR", or "CREW AT ANCHOR" when crew are there (never a name). Right: "SOME HEADING IN" and an engraved riding light when the pub shows one. Under three: "NOTHING TO REPORT". Offline: "NO WORD FROM THE HARBOUR". It pages with the plate. At xxLarge and up, the right side wraps under the left.
- **At the door.** "Drop anchor" beside "Log arrival", once the arrival gate passes (a fresh fix within 60 m). Logging is private and anchoring is showing; neither prompts the other.
- **The harbour sheet.** The counts at the plate's pub; your crew (your own label for each, their state, Steer for, Confirm for anyone waiting, Bring aboard…); and You: the three-position brass switch Dark · Under way · At anchor with its standing line, Seen by (crew only, or crew and harbour), Riding light (at anchor only, lowers after 90 minutes) and Moving on (crew only, 30 minutes). Every switch is in the board's brass. The footer points to Messages' Check In for getting home.
- **The stand view.** With the riding light up, laying the phone face up and still for 3 seconds shows the compass from above with the lamp turned up, the chrome put away, and the plate reading "Room at our table". Lifting it returns to the compass. The screen stays awake only here, and never past the light's 90 minutes. This is also one of the "stand" options for the Lock Screen and home-screen piece the owner asked for (`plan.md`), with no harbour data in any widget.
- **Joining.** An order card from Settings → Harbour → Join, never by itself: four plain facts, an 18+ switch that starts off, and a consent line. On iOS 26 and later the app also asks Apple's Declared Age Range, and refuses an under-18 range.
- **Bringing aboard.** In person by default: a code good for 5 minutes, scanned in Binnacle, then three matching words on both phones and a name you choose for them. In the evening (17:00–05:59) the new crew member sees nothing until you confirm them after 06:00, and unconfirmed crew lapse after 7 days. A one-time link works too, with its key in the fragment and the words read on a call.
- **Settings → Harbour.** Your name for new crew (offered once, at bring-aboard), Crew (with "aboard since" dates, Remove and Report), Seen by, Go dark now, Report a problem, How the harbour works, a labelled Demo harbour switch, and Leave the harbour.
- **Not on the board.** The board is the instrument's, and on the SE a third section wouldn't fit.

Mock-ups of every screen at 402 and 375 points were made on 11 December. If they're added to the repo, they belong in `design/harbour/`.

## States and timers

- One state per person: dark, under way to a pub, or at anchor at one, plus the riding light and Moving on.
- Under way lapses after 45 minutes and at anchor after 2 hours. Opening the app near the pub renews an anchor (at most every 30 minutes); opening it more than 150 m away weighs it.
- Riding light 90 minutes, Moving on 30. Nothing outlasts 06:00 local.
- The server caps these whatever the phone says: under way 60 minutes, anchored 3 hours, token 14 hours.
- Nothing runs in the background.

## Who sees what

| What | Your crew | Others in the harbour | Our server |
|---|---|---|---|
| Your name | the label each of them chose | never | never (offered once, sealed) |
| Under way to, or at anchor at, pub X | yes, with Steer for | only inside a count of three or more, if seen by the harbour | the pub's ID and map square, only if seen by the harbour |
| Riding light | yes | "a riding light" at that pub, with three or more anchored there | a flag on the row |
| Moving on | yes | no | no (sealed) |
| Dark | "Dark", the same as staying in | nothing | nothing |
| The area you're looking at | | | the 1–4 map squares round the plate's pubs; not stored |
| Your position, distance, route, arrival time | never | never | never |
| Last night | | | nothing kept past 06:00 |

Every stranger-facing count starts at three, counts a person from a random 5–20 minutes after they arrive until a random 5–20 minutes after they leave, and changes every 10 minutes. The logbook, pins, share cards and widgets carry nothing from the harbour.

## Rules for BinnacleCore

These go in `BinnacleCore/Sources/BinnacleCore/Harbour.swift` with tests, platform-free; CryptoKit is injected. In brief:

1. A write encodes only a place key, the pub's map square, state, riding light, Seen by, expiry and sealed notes. No coordinate, distance, bearing, speed, accuracy or time beyond expiry.
2. Map squares (Web Mercator zoom 12) come from pubs, never from a fix, and a look asks for at most four. A look never carries a place key.
3. Expiries as above, none past 06:00, tested across both UK clock changes.
4. Anchoring needs `ServiceRules.arrival`; a stale or approximate fix can't anchor, weigh or renew.
5. Counts decode only as words (`nothing | few | several`, `nothing | some | several`) plus a riding-light flag; integers are rejected, and no harbour type holds a count of people.
6. Copy: no digits in stranger tallies, no crew names on the plate, none of the inviting or drinking words above, and a VoiceOver sentence for every state.
7. The needle ignores the harbour: the pick has no harbour input.
8. Looks only while the scene is active: every 90–150 s at random with crew (210–270 s in Low Power Mode), otherwise once per 10-minute epoch.
9. At most 12 writes an hour and 40 a night, and 24 crew.
10. Crew tags change at noon local, and readers ask only for the current night's.
11. Sealed notes hold state, pub, pub coordinate, riding light, Moving on and expiry. No name. They're padded to 256 bytes.
12. Removal drops the friend's tag at once and tells no one. Leaving clears everything and puts the harbour behind consent again.
13. No request of any kind before consent, and consent needs the age confirmation.
14. Crew brought aboard in the evening get no notes until confirmed after 06:00, and lapse after 7 days.
15. The stand view starts only with the riding light up, the phone face up and still; the idle timer is off only there.
16. The demo harbour comes only from `-harbour demo` or its labelled switch, is marked DEMO, and makes no requests.

## The server

`server/harbour/` in the repo: plain JavaScript on Cloudflare Workers with WebCrypto and no runtime packages, a D1 database, and our own domain (the Workers Cache API has no effect on `*.workers.dev`; universal links and the contact address need the domain too).

- **Presence** rows hold a daily random handle, the pub's Place ID and map square, the state, the riding light, a `counts_from` set 5–20 minutes ahead at random, and an expiry. A row that ends leaves an anonymous `wake` row, with no handle, counted for another random 5–20 minutes.
- **Answers** are per map square per 10-minute epoch: buckets and the riding-light flag for places with three or more, nothing for the rest. They're cached at the edge, so D1 is read about once per square, per epoch, per Cloudflare location.
- **Notes** are keyed by tag, served only for an exact tag, and replaced or deleted only by their writer.
- **One live handle per device:** a new token for the same App Attest key ends the old handle. The device-to-handle table and its salt are cleared at 12:00 UTC.
- **Limits:** writes per handle, tokens per device, and bring-aboard slots per day. Looks aren't counted in the database. A Workers spending limit caps runaway charges.
- **Nothing identifying in the tables:** no IP address, user agent or key ID. Reports keep a category, text, an optional reply address and a date, for 90 days.
- **Sweeps** every 10 minutes delete lapsed rows through expiry indexes.

**Cost per active user per night** (assumed: 6 openings, 20 minutes on screen, a crew of 4, 6 state changes): about 25 requests, 130 rows read and 90 rows written. On Cloudflare's prices of 11 December 2026, the free plan's 100,000 rows written a day carry about 1,100 user-nights. The free plan resets at 00:00 UTC, which is mid-evening in a UK summer, so use the paid plan from the first public build. On the paid plan, $5 a month includes 10 million requests, which carry about 400,000 user-nights (about 13,000 a night). Past the included amounts, a user-night costs about $0.0001, mostly in database writes.

**Map data:** nothing extra. Place IDs come with the survey's `MKMapItem`s. Map squares are computed on the phone. Steer for uses the pub coordinate inside the crew note, and no map is drawn. With Google Places as the source, each plate pub needs one free Apple search to find its Place ID.

**CloudKit** was the alternative: no server, but counting, delays and thresholds would run on the client, and each record probably carries a stable creator ID that other users can read (unverified). Crew notes alone would be safe there. The counts belong on our server.

## Safety

- **Strangers** never see a person. They get no names, no digits, nothing below three, random delays both ways and 10-minute steps, and reading reveals only an area. Handles and tags rotate daily.
- **Someone you know** can only become crew through a code or link you confirm. Evening additions wait for a daytime confirmation. The crew list shows your own labels and "aboard since" dates, Remove is quiet, Go dark now hides you at once, and Leave wipes everything.
- **Harassment:** there's no free text between people. A name is offered once and then labelled by the other side.
- **The riding light** is the main remaining risk, by design. Someone you'd rather not meet can walk in and look for the lamp. Against that: it's your choice each time, at anchor only, lowers itself after 90 minutes, shows only where three or more are anchored (so it can't mark a lone person or lure someone to an empty pub), and never says who.
- **Coercion:** someone with your unlocked phone in the daytime can add themselves. The dated list is how you'd notice.
- **Under-18s:** the app is rated 18+, asks age at every join, and uses Declared Age Range on iOS 26. There's no stranger contact, and a report category covers it. Self-declaration can be a lie.
- **Count manipulation:** App Attest and one live handle per device. GPS can be faked, so a fake anchor is possible, and the needle never reads counts.

## Apple and the law

Each constraint once, with its source:

- **App Review Guidelines** (16 October 2026):
  - **1.2:** apps where users contribute content need "A method for filtering objectionable material", reporting "and timely responses", "The ability to block abusive users" and "Published contact information". Here: names are filtered, Report a problem goes to a person, Remove from crew is the block, and the contact address is published. Apps "used primarily for … random or anonymous chat" don't belong, so there are no messages.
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
- Callsigns, profiles, or discovery of strangers.
- Rankings of pubs by crowd, or "busy" labels.
- Notifications and background location.
- History of any kind.
- Harbour data on widgets or the Lock Screen.
- Pins or rank for going out together.

## Also possible, with no server: the Rendezvous card

A share card in the keepsakes' style that names a pub and its street, sent by you through the share sheet to friends you pick, with an optional link that opens Binnacle with the needle on that pub. It carries nothing about you, needs no server or moderation, and can ship before or without the harbour.

## Build order

1. **H0, decisions and paperwork:** the decisions below, the Developer Program, bundle ID and domain, and the lawyer's documents.
2. **H1, the core rules and tests** on Linux.
3. **H2, the server** with its own tests and a staging deploy.
4. **H3, crew:** the lantern, joining, bringing aboard, the sheet's crew and You sections, Settings → Harbour, and the demo.
5. **H4, the counts and the riding light together:** the plate row, Drop anchor, the stand view and their CI shots.
6. **H5, launch readiness:** reports, tuning, safety drills on two or three phones, the App Store answers, and a friends-only TestFlight.

## For the owner to decide

1. Who sees a riding light. Recommended: harbour members reading that area, once three or more are anchored there. The narrower choice is only people anchored at the same pub.
2. Our own Worker on the paid plan, with a spending limit and a domain. Recommended.
3. iOS 18 for the whole app. Recommended.
4. Counts from three, in words, with random delays. Recommended.
5. Evening crew wait for a daytime confirmation. Recommended.
6. Links as well as in person. Recommended, with words read on a call.
7. "Seen by" defaults to crew only. Recommended.
8. The words above.
9. Who reads reports, and how fast. Recommended: within 48 hours.
10. The plate row, or a single engraved mark with the words only in the sheet. Recommended: the row.

## Not verified

- **Cloudflare:** what fails at the free plan's limits, Cache API billing, and how far logging can be turned off.
- **CloudKit:** whether creator IDs are readable.
- **App Attest:** which devices support it, and the effort to verify it in a Worker.
- **iOS:** whether universal links keep their fragment, and the stand view's battery cost and how well it detects face up.
- **App Store:** the privacy-label and age-rating judgments, and export compliance for the crew notes' encryption.
- **Google:** matching Google pubs to Apple Place IDs.
- **Law:** everything in the law section, which is a reading of the Act and search summaries of Ofcom's and the ICO's pages.
- **Measurements:** the cost model's usage assumptions.

## Sources

- App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- Age ratings: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/
- Apple Place IDs: https://developer.apple.com/documentation/mapkit/identifying-unique-locations-with-place-ids
- App Attest: https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity
- Declared Age Range: https://developer.apple.com/documentation/declaredagerange
- TN3162: https://developer.apple.com/documentation/technotes/tn3162-understanding-cloudkit-throttles
- Cloudflare pricing and limits: https://developers.cloudflare.com/workers/platform/pricing/ ; https://developers.cloudflare.com/d1/platform/pricing/ ; https://developers.cloudflare.com/workers/platform/limits/
- Workers Cache API: https://developers.cloudflare.com/workers/runtime-apis/cache/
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
