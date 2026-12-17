# Suffix Serif: what the foundry publishes

Checked 2026-12-11. Every fact below cites the page it came from. Where a page could not be loaded, this file says so and leaves the gap open. Raw HTML, extracted text and screenshots were saved in the study's scratch folder and not kept.

## Short answer

The licence question is settled: on 17 December the owner said his package covers the app, "a closed argument" (`docs/decisions.md`). What follows is kept as background on what the foundry publishes.

- **Nothing is missing.** The foundry lists Suffix Serif as 12 fonts: six weights (Thin, Light, Regular, Medium, Semibold, Bold), each with an italic. Those are the twelve files in `otf/`.
- **There are no sibling families.** The foundry's store has 75 font products and only one is named Suffix: "Suffix Serif | A 6-Weight Text Serif Family". No Suffix Sans, Display or Condensed is listed.
- **OpenType features:** the foundry names only two. One is botanical illustrations as stylistic alternates on uppercase A and B. The other is old-style numerals. It says nothing about small caps, lining or tabular figures, or ligatures.
- **App licence:** the foundry defines an App licence: one app, with the font embedded so end users can't extract or edit it. On the Suffix Serif product page, App is not one of the licence options you can buy (details below).

## 1. Styles and weights the foundry lists

| Fact | Source |
|---|---|
| Product title: "Suffix Serif \| A 6-Weight Text Serif Family". | https://jenwagner.co/products/suffix-serif-a-6-weight-text-serif-family/ |
| Features list: "Suffix Serif Thin, Light, Regular, Medium, Semibold, Bold, & their Italic counterparts (12 fonts total)". | same product page |
| "Note: Each weight includes both regular and italic styles." | same product page |
| The Weight menu offers Family, Essentials, Thin, Light, Regular, Medium, Semibold and Bold. | same product page (`<select id="weight">`) |
| "'Essentials' option includes Light, Regular, and Bold weights; or get every weight with the full family". | same product page |
| Cover image: "(12 FONTS) A SIX-WEIGHT TEXT TYPEFACE from JEN WAGNER CO." | https://i0.wp.com/jenwagner.co/wp-content/uploads/2025/02/Suffix-Samples-Artboard-49.jpg (image on the product page) |
| Specimen image shows Suffix Thin / Light / Regular / Medium / Semibold / Bold, each with its Italic. | https://i0.wp.com/jenwagner.co/wp-content/uploads/2025/02/Suffix-SamplesArtboard-43.jpg (image on the product page) |
| Blog: "Suffix Serif comes in twelve styles across six weights, from thin to bold." | https://jenwagner.co/suffix-serif-it-started-in-an-antique-store/ (posted May 1, 2025) |
| There is also a free demo, offered "for testing/pitching purposes only". | https://jenwagner.co/suffix-demo/ |

**Compared with the files sent** (the OpenType conversions in `fonts/`, read with fontTools): there are 12 files, Thin, Light, Regular, Medium, Semibold and Bold, each with an italic. They match the foundry's list one for one. All twelve are version 1.000, copyright "Jen Wagner LLC 2025", manufacturer "Jen Wagner Co.", and each has 371 glyphs. One file detail matters for weight mapping: the OS/2 weight class is 100, 300, 400, 500, 600 and **800 for Bold** (not 700).

## 2. Sibling families under the Suffix name

| Fact | Source |
|---|---|
| The foundry's store lists 75 font products. "Suffix Serif \| A 6-Weight Text Serif Family" is the only one whose name contains "Suffix". | https://jenwagner.co/wp-json/wc/store/v1/products?per_page=100&category=fonts (the site's own WooCommerce store API) |
| Site search for "suffix" returns three items: the product, the demo page and the blog post. No other Suffix family appears. | https://jenwagner.co/wp-json/wp/v2/search?search=suffix&per_page=50 |
| "Suffix Serif" is the only Suffix item on the foundry's all-fonts and serif shop pages. | https://jenwagner.co/shop-all-fonts/ and https://jenwagner.co/shop-serif-fonts/ |

**There is an unrelated "Suffix" font.** MyFonts lists a family called "Suffix" by Obelisk Gestalt (https://www.myfonts.com/collections/suffix-font-obelisk-gestalt). A different foundry makes it, and it is not related to Jen Wagner's Suffix Serif. The web search summary described it as including a monospaced member, but I did not open that page, so treat that detail as unverified.

**Not a sibling, but noted:** search snippets of the foundry's own social posts say Suffix was paired with her Apéritif Serif. Apéritif is a separate family. I could not fetch those posts (TikTok, Threads, LinkedIn), so that pairing is unverified.

## 3. OpenType features the foundry lists

| Fact | Source |
|---|---|
| Features list: "Numbers & punctuation", "Foreign language support", "Botanical illustrations via A + B alternates". | https://jenwagner.co/products/suffix-serif-a-6-weight-text-serif-family/ |
| "I also included the botanical illustrations as character alternates for the uppercase A and B, so you can create borders by typing ABABAB and switching on the stylistic alternates." | https://jenwagner.co/suffix-serif-it-started-in-an-antique-store/ |
| "...a typeface that captures the warmth and soul of letterpress, with old-style numerals that add a touch of elegance to paragraphs." | same blog post |
| Small caps, lining figures, tabular figures, ligatures, other alternates, and which languages "Foreign language support" covers: **not mentioned anywhere** on the product page, blog post, demo page, licensing page or EULA. | the pages above |

**What the sent files contain** (fontTools, not foundry claims):
- GSUB features: `aalt, calt, ccmp, liga, locl, salt, ss01`. GPOS features: `kern, mark, mkmk`. All twelve files have the same set.
- `ss01` and `salt` both swap A to `A.ss01` and B to `B.ss01`. These are the botanical ornaments. The specimen image above shows them as a border.
- `liga` covers f-ligatures: fi, fl, ffi, ffl, plus ff, fb, fh, fj, fk, ffb, ffh, ffj, ffk. Some of these are mapped to Private Use Area codepoints.
- **Figures:** there are no `lnum`, `tnum`, `onum`, `pnum`, `smcp` or `c2sc` features, and no alternate figure glyphs. The default digits are old-style: in Regular, 3/4/5/7/9 descend to about -270 units, and 6/8 rise to about 830, above the x-height of 500. They are also proportional, with advance widths from 393 to 705 units. So the files offer no lining or tabular figures.
- Small caps: none. Glyphs with suffixes are limited to `A.ss01`, `B.ss01`, the three named f-ligatures, `hyphen.alt`, `endash.alt`, `emdash.alt` and `uni030C.alt`.

## 4. Licence types and what the App licence covers

### Options offered on the Suffix Serif product page

The licence menu on https://jenwagner.co/products/suffix-serif-a-6-weight-text-serif-family/ (`<select id="license">` and the page's variations data), USD prices as listed on 2026-12-11:

| Licence | Family | Essentials | Single weight |
|---|---|---|---|
| Desktop | $129 | $99 | $49 |
| Desktop + Web, 10k pageviews/month | $199 | $158 | n/a |
| Web, 10k pageviews/month | $129 | $99 | $49 |
| Web, 100k pageviews/month | $329 | n/a | n/a |
| Web, 1m pageviews/month | $1,645 | n/a | n/a |
| Web, unlimited pageviews/month | $5,990 | n/a | n/a |
| e-Pub | $258 | n/a | n/a |
| Template | $3,990 | n/a | $750 |

**App is not a buyable option for Suffix Serif on that page.** The store API defines "App" as a licence term for this product (https://jenwagner.co/wp-json/wc/store/v1/products?search=suffix), but the product has no App variation: 29 variations, none of them App, and App does not appear in the page's licence menu. By comparison, 58 of the foundry's 75 products do have an App variation, from the same store API. The page doesn't say how to get an App licence for Suffix. The licensing page offers a custom licence ("get a custom license"), and the product page says "Have a different question or a special use you need a license for? Just shoot me an email at support@jenwagner.co". I do not know what the owner's own licence says. His receipt or licence document is the authority on what he bought.

### What each licence covers, in the foundry's words

From https://www.jenwagner.co/licensing (tabbed panels; I confirmed which items are allowed and which are excluded from the check and cross icons in rendered screenshots, `web/lic-app.png` and `web/lic-web.png`):

**App:** "A one-time use in a single commercial mobile or web software application (an 'app')"
- Allowed: "One single app"; "Embedding on one mobile or web app that you own"; "Using the code to embed the Product in the app in such a way that the Product remains unextractable and uneditable by the end user".
- Not allowed: "Resale or sub-licensing, unless you are using the Product in connection with an app to be delivered to a client"; "On-demand printing platforms or applications"; "Use in design applications such as Canva or Illustrator"; "Use in physical games"; "Use in or on physical or digital products for sale, including templates"; "Desktop use"; "Any other use not specifically permitted by this App License".
- "ADDITIONAL TERMS: If you are creating a software application for a third-party (client), you must obtain a separate license for each application". "SEATS: One license per application".

**Web:** one website you own, with page views "truthfully and accurately" matched to the tier.
- Allowed: "One website that you own"; embedding on that site (a Squarespace site plus a Shopify store "counts as one website"); "Using the @font-face selector in CSS files on the website you own"; "Use of conversion or editing tools".
- Not allowed: resale or sub-licensing; on-demand printing; design apps such as Canva or Illustrator; "Use in physical or mobile, online, or digital games"; products for sale, including templates; "Desktop use".
- "SEATS: One license per site".

**Desktop:**
- Allowed: desktop and online design programs such as Canva; logos; pre-made logos for sale (one licence per logo); social media; packaging; physical products; commercial printing; paid ads; "Websites (in rasterized form only)" and "Games (in rasterized form only)".
- Not allowed: resale, or use as the basis for another font; "Embedding"; "Broadcast and streaming"; commercial products from which the font "may be extracted and/or re-used"; server installation unless every user with access is covered; "Any use not specifically permitted by this Desktop License".
- "SEATS: One license per seat".
- `web/lic-desktop.png` confirms which items are allowed and which are not.

**Other licence types on the page:** Broadcast, e-Pub, Server, Template, Platform (SaaS design platforms, renewed annually) and Testing (mockups and pitches only).

The product page's FAQ, on the product page itself: "App licenses are appropriate when you'd like to use the font as non-editable text in an app. Note: this does not cover print-on-demand or customizable design apps (i.e. Canva, Over, etc.)." Also: "If you'd like to use the font on your website (outside of a rasterized image), you'll need a web license as well."

The EULA, https://jenwagner.co/eula (effective June 26, 2025, Jen Wagner LLC, a Tennessee LLC), summarises the App licence as: "Permitted: Use in one mobile or web app; Embedding in a way that prevents extraction. Prohibited: Use in other platforms, games, or template products. Seats: One per app. Additional Terms: One license per app per client." Section 2 says: "You may not redistribute, alter, or reverse-engineer Products without explicit permission." Section 1 prohibits "NFTs, machine learning, and any offensive or illegal content". Section 4 says attribution is "appreciated but not required".

The enterprise page, https://jenwagner.co/enterprise, lists Server, Broadcast, Platform, Unlimited and custom licences. It does not mention an app tier.

### Points for the owner to check with the foundry

These are my reading of the pages, not the foundry's statements:
- **The Web licence and the App licence are separate.** On the foundry's terms, using Suffix on a website and inside the iPhone app needs both a Web licence and an App licence.
- **File conversion.** The Web licence explicitly allows "conversion or editing tools". The App licence text does not mention conversion, and the EULA forbids altering Products "without explicit permission". The files here were converted to OpenType CFF. If the app ships converted files rather than the files as delivered, it is worth confirming that with the foundry.
- **"Unextractable" in an iOS app.** Whether a font bundled inside an iOS app counts as "unextractable and uneditable" in the foundry's sense is not addressed on any page. Only the foundry can answer that.

## 5. Marketplace listings

| Marketplace | Result | Source |
|---|---|---|
| MyFonts | The Jen Wagner Co. foundry page loaded in Chromium and lists 12 families. Suffix is not among them. Searching "suffix serif" returns "No results found" apart from the unrelated Obelisk Gestalt "Suffix". | https://www.myfonts.com/collections/jen-wagner-foundry ; https://www.myfonts.com/search?query=suffix%20serif |
| Creative Market | The Jen Wagner Co shop page 1 of 6 loaded: 24 listings, no Suffix. Pages 2 to 6 and `/fonts` returned HTTP 403, so they were not checked. A Creative Market search for "suffix serif" showed no Suffix Serif in the first 20 results. **Not verified that it is absent from the whole shop.** | https://creativemarket.com/JenWagnerCo ; https://creativemarket.com/search/suffix-serif |
| Fontspring | **Could not fetch.** Every request returned HTTP 403 with a "Just a moment..." bot challenge (WebFetch, curl and headless Chromium). Web search results list Jen Wagner Co families on Fontspring but none named Suffix, which proves nothing either way. | https://www.fontspring.com/foundry/jen-wagner-co ; https://www.fontspring.com/fonts/jen-wagner-co/suffix-serif |
| Creative Fabrica | **Could not fetch** (HTTP 403 bot challenge). | https://www.creativefabrica.com/?s=suffix+serif |

The foundry's own site is the only place where I could confirm a Suffix Serif listing.

## 6. Background from the foundry

- Blog: the design is a revival of type from a letterpress book found in a Nashville antique store in December 2024. The original was "printed in a single weight", and "I only had 5 or 6 italic letters to use to interpret the entire italic style". Contrast was added later "for better legibility". The ampersand "was fully interpreted ... without a reference". Source: https://jenwagner.co/suffix-serif-it-started-in-an-antique-store/
- The specimen image caption calls it "a text type revival from a letterpress book ... dating back to 1912", made "to be easy to read at small scales, and stunningly crisp at large scales". The blog says a handwritten note inside the front cover reads "Margaret J. Neary, August 1915". The two dates don't conflict: 1912 is the book's date, and the 1915 note is an inscription in it. Source: https://i0.wp.com/jenwagner.co/wp-content/uploads/2025/02/Suffix-SamplesArtboard-43.jpg
- The product page: "Use this classic, refined serif for anything from body copy to quotes to logos and headers."
