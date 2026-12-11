# Going out together: a proposal

> **Out of date; a rewrite is pending.** This was written before the owner's direction in `CLAUDE.md` ("Direction comes from the owner"). The "house rules" it weighs each idea against were Claude's defaults, never rules, and "nothing that invites people out" is withdrawn: so wherever an idea below "bends" or "breaks" a house rule, that's no reason against it, and question 1 under "For the owner to decide" is moot. The owner has settled part of the rest. He wants social features, tasteful and opt-in: seeing who else is heading to a pub or already anchored there, dropping an anchor, being findable if you choose. Beyond a friends-only crew (b), this proposal put those under the open call in (c), so its "don't build" and "Drop (c)" no longer stand for them. Racing and buying rounds are dropped. What Apple's guidelines and the law are quoted as saying isn't changed by any of this, and still needs a lawyer's reading before anything ships.

Nothing here is built. Written 11 December 2026 for the owner, who asked for "an open call ... find others ... heading towards a pint ... join others for a drink and perhaps even buy them a round or race them there". It isn't legal advice: a lawyer checks anything here before it ships.

## The short of it

- **(a) Rendezvous card**: worth building. No server, low App Review risk, and it needs one house rule reworded.
- **(b) A friends-only crew for one night**: a maybe. No server of ours, but iPhone-only, and UK online-safety law applies.
- **(c) Open call, buying rounds, racing**: don't build. Each breaks a house rule and runs into an App Store guideline or Scots law, and features that point strangers at each other have a bad record.

## What the rules say

**Apple** (App Review Guidelines, last updated 16 October 2026):

- 1.4.3: apps that "encourage consumption of … excessive amounts of alcohol are not permitted". The house rules are Binnacle's answer to this.
- 1.4.5: "Apps should not urge customers to participate in activities (like bets, challenges, etc.) or use their devices in a way that risks physical harm to themselves or others." A race is a challenge. 1.4.4: never "encourage drunk driving or other reckless behavior such as excessive speed."
- 1.2: apps where users share content need "A method for filtering objectionable material", "A mechanism to report offensive content and timely responses to concerns", "The ability to block abusive users" and "Published contact information". Meeting strangers isn't banned (dating apps exist), but an open call carries all four.
- 5.1.1(iii) prefers "a share sheet". 5.1.1(v): accounts need "account deletion within the app". 5.1.5: "obtain consent before collecting, transmitting, or using location data."
- 3.1.3(e): goods "consumed outside of the app" use "purchase methods other than in-app purchase", so buying a round means Apple Pay or a card through a payment company.

**Scotland** (Licensing (Scotland) Act 2005):

- Schedule 3, paragraph 8 binds the pub's licence. A promotion "in connection with the premises" is irresponsible if it gives a drink "free of charge or at a reduced price on the purchase of one or more drinks", "rewards or encourages … drinking alcohol quickly" or "offers alcohol as a reward or prize". A pint for winning a race, or a cut-price round through a partner pub, puts the pub in breach. A friend paying full price isn't a promotion, on my reading.
- s.112: getting alcohol "for consumption on the premises by a person who is drunk" is an offence, and someone buying from across town can't see who's drunk. ss.104A and 104B: buying alcohol "for" or "on behalf of" under-18s is an offence, and Binnacle's age check is self-declared. s.1: alcohol is sold only "under and in accordance with" a premises or occasional licence, so if Binnacle took the money, a lawyer must say who is selling.
- Road Traffic Act 1988 s.12, which applies in Scotland: whoever "promotes or takes part in a race or trial of speed between motor vehicles on a public way is guilty of an offence."

**Online Safety Act 2023** s.3: a "user-to-user service" lets content "shared on the service by a user" be "encountered by another user". (b) and (c) fit that, and must keep a written illegal-content risk assessment, however small the service. (a) doesn't: the card leaves through WhatsApp or Messages.

## The record elsewhere

- In 2019 Pen Test Partners pinpointed Grindr, Romeo, Recon and 3fun users from the "distance away" figure alone. An arrival time at a known pub leaks the same way. In 2020 Strava made Flyby (strangers who crossed your route) off by default after safety complaints.
- The National Crime Agency counted 33 reported rapes at a first meeting after online contact in 2009 and 184 in 2014 (as reported by Vice in 2016). In 2022 it said the level had "remained fairly stable since 2015".
- In Scotland, victims believed 35% of violent offenders were "under the influence of alcohol" (2023/24), and "pedestrian impaired by alcohol" was a factor in 6% of fatal road accidents (2018).
- Strangers already buy each other drinks by app: Wetherspoon's app orders to any table number. A Vice writer who posted his table number in 2018 was sent pints, cocktail pitchers and about 15 sambucas.

## The three tiers

### (a) Rendezvous card

A Rendezvous button on a logbook entry, or on the plate, opens the share sheet with a card in the keepsakes' style: the pub's name and its street, and nothing about you. You pick the friends in WhatsApp or Messages. Optionally, a link opens Binnacle on their phone with the needle on that pub.

- **Needs:** no server, accounts, moderation or running cost. A link needs URL handling plus a domain serving one static file (a universal link), or a custom scheme, which WhatsApp may not make tappable (not checked). No Apple Maps link: Maps offers driving directions.
- **House rules:** it bends "nothing that invites people out" (you invite, the app doesn't), and the keepsakes' rule that a card never says where you are now.
- **App Review risk:** low. Share sheet only; nothing collected or shared on a service of ours.
- **Safety:** the card carries the pub's position, never yours: no bearing or distance from you (a bearing from where you stand puts you on a line through the pub), no arrival time. It goes only on your tap, to people you pick, and the app never suggests it. For getting home, point to Apple's Check In in Messages (iOS 17 and later).

### (b) A friends-only crew for one night

One person starts a crew and invites friends by link. Members see each other's chosen pub, an arrival time rounded to five minutes, and "alongside" once logged. No map, no positions, no chat. Gone at 06:00.

- **Needs:** CloudKit sharing. Records count towards the starter's iCloud storage and are "not visible to the application developer via the Developer Portal". Each member needs "an active iCloud account", so no Android friends. I found no automatic expiry, so the starter's app deletes the crew at 06:00 and every phone hides anything older; if the starter's phone stays off, the data waits in their iCloud.
- **House rules:** it bends the invitation rule further: the app now arranges the night.
- **App Review risk:** medium to low. Location leaves only as a destination and an arrival time, with consent each night; declare "Shared Location" for the age rating. No free text, but have leave, remove and a contact address ready for 1.2.
- **Law:** probably in the Online Safety Act's scope, so a risk assessment. The ICO treats geolocation tracking, with other risk factors, as a trigger for a data-protection impact assessment; do one anyway.
- **Safety:** opt in each night, by invitation only; leave at any time, with your entry deleted at once; the starter can remove people; no history. Arrivals show without times or order, so it's never a race. Arrival times follow each member's passage, so the passenger rules hold.

### (c) Open call, rounds, racing

- **Needs:** a server of our own; Sign in with Apple and deletion in the app; filtering, reporting, blocking and a contact; someone answering reports from 17:00 to 06:00 every night; the Act's full duties; an impact assessment. Rounds add a payment company, partner pubs and a lawyer. I couldn't price it; the person on call costs more than the hosting.
- **House rules:** it breaks every one it touches. It invites people out by design, a round counts drinks, a road race undoes the passenger framing, and a race on foot rewards hurrying after a drink.
- **App Review risk:** high (1.2, 1.4.3, 1.4.4, 1.4.5).
- **Safety:** telling strangers where you'll be in ten minutes is the Grindr and Strava pattern. Add meeting strangers after a drink, buying for people you can't see, and a race there. I can't make that safe.

## What I'd do

Build (a) after the keepsakes, with the house rule reworded to: "Binnacle never prompts anyone to go out. You can tell friends you choose where you're heading." Keep (b) as a maybe: decide after some real nights with (a), and run Ofcom's regulation checker before any code. Drop (c).

A sealed pin for logging a pub a friend sent you on a card (it needs the link) would count a place, not a drink. It's listed for completeness: it rewards going where you were asked, which sits close to the invitation line, and I'd leave it out.

## For the owner to decide

1. Reword "nothing that invites people out"? Yes or no, and the wording.
2. (a): now or later; with a link (needs a domain) or as an image only?
3. (b): wanted, given iPhone-only and a risk assessment?
4. (c): confirm it's off.
5. The Rendezvous pin: in or out?

## Not verified

Ofcom's pages refused automated reads, so the Online Safety Act reading is mine, from the Act itself. The NCA's figures are Vice's account. Not checked: custom-scheme links in WhatsApp, CloudKit's live updates, the lack of a CloudKit expiry. Sources marked "summary" were read through search results only.

## Sources (read 11 December 2026)

- Apple: App Review Guidelines https://developer.apple.com/app-store/review/guidelines/ · Age ratings https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/ · CKShare https://developer.apple.com/documentation/cloudkit/ckshare · Shared database https://developer.apple.com/documentation/cloudkit/ckdatabase/scope/shared · Check In (summary) https://support.apple.com/guide/personal-safety/ips56b5bc469/web
- Licensing (Scotland) Act 2005, under https://www.legislation.gov.uk/asp/2005/16/ : schedule/3/paragraph/8, section/1, section/104A, section/104B, section/112
- Road Traffic Act 1988 s.12 https://www.legislation.gov.uk/ukpga/1988/52/section/12 · Online Safety Act 2023 s.3 https://www.legislation.gov.uk/ukpga/2023/50/section/3
- ICO (summary) https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/accountability-and-governance/data-protection-impact-assessments-dpias/examples-of-processing-likely-to-result-in-high-risk
- Pen Test Partners coverage (summary) https://thenextweb.com/news/researchers-popular-gay-dating-apps-are-still-leaking-users-location-data · Strava (summary) https://cyclingweekly.com/news/latest-news/strava-removes-automatic-flybys-after-safety-concerns-472797
- Vice on the NCA, 8 February 2016 https://www.vice.com/en/article/online-dating-rape-reports-rise-450-percent-in-five-years/ · NCA, 24 February 2022 https://nationalcrimeagency.gov.uk/news/more-under-20s-sexually-assaulted-after-meeting-offenders-on-dating-sites
- Scottish Crime and Justice Survey 2023/24 https://www.gov.scot/publications/scottish-crime-and-justice-survey-2023-24-main-findings/pages/violent-crime · Road casualties Scotland 2018 https://www.transport.gov.scot/publication/reported-road-casualties-scotland-2018/article-2-contributory-factors/
- Vice on the Wetherspoon app, 28 March 2018 https://www.vice.com/en/article/i-had-to-eat-and-drink-everything-ordered-for-me-on-that-wetherspoon-app
