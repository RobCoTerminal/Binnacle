# Owner decisions

The owner's own calls, newest first, so they survive a lost session. `docs/plan.md` is the handoff; this is the record of what he decided. Quotes are his words (dictated by voice; obvious mis-transcriptions fixed in brackets).

## 22 December 2026

- **How Claude works here.** With a new model as the project's default, he asked Claude to study its published guide, "compare it to our existing documentation and revise and refine ours where they need to be according to this guide as well as any skills that might clash or contradict. Make it for the best health, output quality, and fitting to my taste and preferences." What came of it is "How to work here" in `CLAUDE.md` and "How much" in `docs/review.md`; the wording and the limits in them are Claude's defaults.

## 17 December 2026

Answers to the list of open questions Claude brought him.

- **Apple Developer Program.** "I am sorting it out."
- **The domain.** "Doing the payment for the domain. I will get a domain on Cloudflare and build the website on it." The harbour's server waits for it and for his go-ahead, as before.
- **The fonts' licence is settled.** "The font, don't worry about it, we have full access to it with the package that's given to us. That's a closed argument." Don't raise it again.
- **Terms and disclaimer.** "We will refine the final terms and disclaimer before publishing."
- **Type.** "The app's typeface will be Suffix Serif." With Claude's leans from `docs/type.md` (the role map, live figures in fixed cells). The compass card: "we can use Suffix if it works. If not, go with your lean", which is Charter Bold, the bezel's face, "with the best and cohesive looking".
- **The generated art.** "Yes, continue with the generated art. Use the best blend to make them look the best, cohesive and perfectly blended with the full system and the aesthetic and the design." The seal stays the compass rose and Scapa Flow stays held, as nothing changed them.
- **The icon.** "We can use the compass card." Claude reads this as the icon question's answer: the icon is made from the app's own compass card, not generated art or a commission.
- **Google Places.** "Find the best way to use Google Maps as well, because it's more popular, it has more pubs and more information." Google becomes the main source.
- **Precise location.** "We should turn on precise location in the app, ask for a brief permission, and state that it needs to work the best."
- **Share cards.** "Make sure the share cards carry the best aesthetic with the best design and the highest production quality of graphic design, so people would be proud and happy to share them and show them."
- **Lock Screen and home screen widgets.** "Let's just utilize the best blend of aesthetic and tasteful functionality, whatever works the best. Minimal aesthetic beauty."
- **Instagram Stories button.** "Meta app ID. Keep it open, I will bring it."
- **The Rendezvous card.** "Rendezvous card is a good idea. Keep it up." Build it.
- Not answered, so they keep what's built: the cardinal letters' place, the defaults in the plan's "Open to the owner" list (called "Waiting on the owner" until the plan was split that evening), and the SE at AX3 with Drop anchor.

## 15 December 2026

- **Nothing older than the iPhone 11.** Asked whether the iPhone SE needs supporting, and told that the App Store can't leave a model out: "okay then if they don't let us exclude it keep going", then "[I] don't wanna go older than iPhone 11". The minimum is now iOS 26, which runs on the iPhone 11 and later and the iPhone SE (2nd generation, 2020, and later) and not on the iPhone XS, XS Max or XR (2018). iOS 27 runs on the same phones. This replaces "iOS 18 as the minimum" of 11 December. The SE stays supported, and CI keeps shooting it: it's the only 2x screen CI shoots.
- **Don't stop to ask.** "Stop asking me for permissions, keep working." (Between 12 and 15 December.) Claude's reading: spending, anything public in his name, anything that can't be undone, and his own calls still go to him first.

## 12 December 2026

- **The art: route A.** "Continue with route A. I want to see the badges and art pieces stand out unique, tasteful, beautiful and blended well together. I don't want to see typical AI slop generations. Proceed with finesse and aesthetic attention." Route A as proposed in `design/art-tests/README.md`: GPT Image 2.6 at xhigh for the pins and the two insignia bases, Nano Banana 3 for their normal maps and the paper, about 135 credits. The set is finished in `design/art/` (88.5 credits). Still his to decide: the seal's device (the compass rose is Claude's lean), Scapa Flow, and wiring the set into the app (`docs/plan.md`).
- **Art to the compass's standard.** "The badges and the achievements, their art and logo don't look as good as the compass that we created. The badges, arts, certificates, and every other UI and UX elements also need to carry the highest production quality, effort, and thoughtful design behind them." Image generation is open to use: "If need be, we can utilize some high-quality image generation", through the Higgsfield connector he has (1,000 credits on the Plus plan when checked), "for the icons, badges, and everything we need for the app as you see fit, most aesthetic and tasteful". So the code-drawn stand-ins no longer wait only for a human engraver: generated art can replace them. Claude's cautions, said once: generated art has its light baked in (reconciled with the live light by rendering from the compass's key and adding a live highlight in code), lettering stays live type, and AI-generated art has weaker copyright protection, most relevant for the app icon.
- **Models.** "Nano Banana 3 is discounted on Higgsfield, it can give PNG 4K images, with high thinking. GPT Sunburst 2.6 also available, both very good models can be used high res, and high detail, high thinking modes with detailed, precise, surgical control of prompts." On his account: Nano Banana 3 at 4K PNG, high thinking, transparent, 2 credits an image (up to 14 reference images, masked edits); GPT Image 2.6 at max quality, 4K, transparent, 12 credits.
- **The fonts secret is in.** He added `BINNACLE_FONTS_KEY`, so CI builds with Suffix Serif.

## 11 December 2026, night

- **The repo stays public.** He first said "we can't keep it public", then, once the cost was clear: "You don't need to make it private. I said we can remain public to utilize the best options and the free minutes that it's giving us." Public repos run GitHub's standard runners free, macOS included; a private repo would get about six app builds a month free. So the fonts stay encrypted in `fonts/` (`fonts/README.md`), and nothing secret is ever committed.
- **Type.** "Ensure we have … good understanding of every font option available to us in this Suffix family." `docs/type.md` is that guide, from a full study of the twelve files.
- "Good, beautiful, cohesive aesthetic." Keep working.

## 11 December 2026, evening

- **No hard rails.** "I don't want hard concrete rules and hard cemented rails of restriction." Claude's choices are defaults he can change (`CLAUDE.md`, "Direction comes from the owner").
- **The harbour: build it.** "Yes, build the harbor." Opt-in social layer from `docs/social.md`, with these settings:
  - Rounded counts for strangers: yes ("Rounded counts, it's good").
  - An opt-in nightly callsign, and "You can change your name or choose to keep the same one going on."
  - Friends are added by matching three words on both phones; that's enough. No next-day wait for friends added in the evening.
  - The riding light lowers itself after **3 hours** (the proposal said 90 minutes).
  - Server: the starter (free) Cloudflare plan, on a full domain the owner buys. "I will get the Cloudflare domain and server done later on." Claude writes the server code; nothing is deployed until he's set up the domain and says so.
  - iOS 18 as the minimum: yes. (Replaced on 15 December by iOS 26: nothing older than the iPhone 11.)
  - "Let's make sure the app performance and the quality features are prioritized."
  - "The best blend of social features, marketing features, interesting and fun to use, and safety limits blended perfectly in a good balance."
- **Words: go with Claude's leans** ("Go with your leans", changes made for accuracy):
  - Crossing the Line → Courtesy Flag; Blue Nose → Arctic Circle; Admiralty Chart → Old Hand; Certificate of Rating → Certificate of Service.
  - Drop the logbook's "N more pubs to …" countdown and its progress bar.
  - Keep "pint" on the bezel ("You can keep pint, it's good"). Keep the officer ranks up to Admiral.
  - Also applied under the same "go with your leans", from the same brief's list, as Claude's leans he can undo: Long Haul → Overland (a cairn beside a hill path, not a capstan); Charted Waters counts pubs in five different towns instead of ten pubs; Old Hand gets a sextant and Courtesy Flag a yacht flying its flag under the spreader; the papers read "having kept a true log" with no pub count; the shared cards drop the pub tally and the ribbon rack "in order of precedence"; and from Lieutenant up the insignia's rope rim (a Royal Navy ship's badge without its crown) becomes a ring of degree marks. The board's pint-glass mark stays with "pint".
- **Fonts.** The owner supplied Suffix Serif (Jen Wagner Co.): "I have full permission to use them for online web and application purposes. These belong to me, full licensed." Test it across the app, and tell him which weights are missing ("I can send more"). Kept encrypted in `fonts/` (see `fonts/README.md`). He then sent Regular, Medium and Semibold with their italics, and finally Thin with its italic, so the family is complete: Thin, Light, Regular, Medium, Semibold and Bold, each with an italic. On the repo: "if you can turn the repo to private as well, it's fine. It doesn't matter."
- **Name.** "Binnacle Compass" for the App Store, subtitle "True bearing to the pub", with "True bearing to the closest pint" as the alternate.

## 11 December 2026, afternoon

- Social features are wanted when tasteful, opt-in and within the App Store's rules. Racing and buying rounds are dropped. The rule "nothing that invites people out" was Claude's, not his, and is withdrawn.
- The survey (his idea): chart the waters on opening, have the data ready, survey again on leaving them, and by hand.
- Keepsakes: badges and achievements, stylish and shareable to WhatsApp, Instagram stories and the photo library.

## Earlier

- 10 December: a fun, quirky, tasteful pub compass with a Northern Scottish naval look; badges and pins; "not encourage day drinking or excessive drinking". iPhone only, fully native.
- 11 December: the switchboard (pint or north; on foot or by ship). "The driving option is meant for friend groups, like if you are the passenger … We don't allow or condone drinking and driving."
