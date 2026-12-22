# The app's charts client: three design drafts

Drafts, not built and not agreed. This is the app's side of Google as the main pub source, through the harbour's Worker (`docs/google.md`; `docs/harbour-api.md`, "Charts"). Three designs were written side by side on 19 December 2026, each reading the code as it stood at commit `4779038`. The step that would have merged them into one and checked them against the server and the survey never ran, so where they disagree nothing is settled, and no claim here has been checked by a second reader. Every choice in them is Claude's default, the owner's to change.

To pick this up:

1. Merge the three into one design. They overlap on the wire types, the allowance shared by soundings and times (10 a minute, 120 a night), what `returned` and `more` mean, and what happens when the charts are off.
2. Check it against `server/src` and `server/tests/fixtures/charts.json`, and against `Chart.swift` and its tests.
3. Build it in small steps, the core first, with Apple Maps, the pasted-key path and the demo unchanged.

Nothing here can run for real until the Worker is deployed, which waits on the owner (`docs/plan.md`, "Waiting on the owner").

## The survey on fixed map tiles

### In short

My recommendation: the harbour Worker source gets a second grid, Web Mercator tiles. Apple Maps, the direct-Google dev path and the demo stay on today's squares round the origin, unchanged to the bit. All 60 existing ChartTests pass unchanged against a prototype of this design (a throwaway copy).

The tiles reuse TileKey. Level 0 is z10 and level 7 is z17, and x/y are absolute. Every piece of chart geometry goes through a new Chart.rect(tile). On the origin grid rect() is built from TileKey's own expressions, which is why nothing changes there. The roots are the zoom-10 tiles that touch the 10 km disc: 1 to 4 in Britain, 4 to 9 at 70° N, 9 to 14 at 78° N. The first sounding is the z10 tile under you.

Today's vouching rule does not hold for the Worker's rectangle, for two reasons:
- **Clipping.** An unclipped vouched disc claims a neighbouring square that was never searched. The prototype reproduces this.
- **Ranking.** Google's Text Search page doesn't say which point DISTANCE ranks from. It also says the results are "not guaranteed to be consistent" and caps at 60 across pages.

So the Worker source vouches for nothing (my default). In the model that costs about 2% more requests (153 vs 150). If Google's order is not nearest-from-the-middle, keeping the vouch gives 30 wrong picks in 246 against 0 without it.

"Full" for the Worker is `more || returned >= 20`.

On the 120 cap and the 10 a minute (sounding requests only; times calls come on top):
- **First bearing:** 1–10 sounds on fixed tiles, against 1–7 on the origin grid. The origin grid is cheaper in suburbs and the countryside, because its first sounding is centred on you.
- **2 km walk:** 0–15 on fixed tiles, against 0–32.
- **A modelled 5-hour, 4-stop evening:** 2–41 sounds with 4-hour charts, 12–90 with 30-minute charts.
- **Night total:** with about 25 times calls added, the worst case nears 120 only with 30-minute charts.
- **Per minute:** at most 7 sounds in any minute in Britain and 10 at Tromsø, and the server's 10 a minute counts times calls too.

These figures are from invented towns, so they are estimates, not measurements.

### The design

EVERYTHING BELOW IS CLAUDE'S DESIGN, MADE OF DEFAULTS THE OWNER CAN CHANGE. The numbers come from a model of invented towns. The prototype was a scratch copy and is not kept.

== 1. What the survey does today (cited) ==
- The squares. TileKey (BinnacleCore/Sources/BinnacleCore/Chart.swift:99-146) is a quadtree laid round the chart's origin. Its root is 20 km across (rootSide = 2*Survey.radius, :107; minX = -R + ix*side, :110). The finest is level 7, 156.25 m (Survey.finestLevel, :29). The geometry hangs off the key itself: side, minX/minY, centre, coverRadius, corners, distance(to:), contains, touchesChart (:109-139).
- The first sounding is always .root (need(), :444). Its query area is the chart's own disc (area(for:), :275-278: radius Survey.radius for .root). So the centre of the first query sent to Apple or to Google direct is the origin, to the metre.
- Splitting. wanted() (:391-419) visits from .root. It takes a tile's children instead of the tile when `tile.side > max(Survey.coarsestUseful * radius, Survey.probeSide)` (:406; 2.5 and 625 m, :32 and :34), or when density × queryArea ≥ splitAt × cap (:407; splitAt 1.0, :38). queryArea is π r² for nearest-first sources (the circle) and side² otherwise (:423-426).
- Vouching. In record() (:287-313), a full nearest-first answer appends Disc(centre: tile.centre, radius: farthest returned − 1 m) (:299-304). Disc.covers checks all four corners of a tile against that radius (:255-257), with no clip. isCharted(tile) is "it or an ancestor came back .complete or .floor, or a vouched disc covers it" (:356-366). The rule leans on Nearby Search ranking from the circle's centre: requestBody sends a circle plus rankPreference DISTANCE (GooglePlaces.swift:40-48), and ChartTests.testGooglesCapIsWhatTheRequestAsksFor checks exactly that (ChartTests.swift:468-473).
- Fullness. AppModel judges it (Binnacle/Model/AppModel.swift:1119-1121): ObservedCap for Apple, `counts.contains { $0 >= cap }` otherwise. `counts` is GooglePlaces.Answer.returned (GooglePlaces.swift:73-76, 101).
- How AppModel drives it:
  - beginChart builds Chart(origin:surveyedAt:traits: provider.traits, carrying:) (:996).
  - soundNext walks need.queue, takes the budget and calls sound(tile, area: chart.area(for: tile)) (:1030-1087, :1054).
  - The provider gets only the SoundingArea (PubProviders.swift:22-25). Apple builds its region from centre+side (:97-101); Google direct sends centre+radius (:158-173).
  - Traits are told apart by equality: the budget at :907-909, fullness at :1119, the refund at :1207, the readout at :1335.

== 2. Which grid for which source ==
Decision (my default): the grid follows the source, through a new SourceTraits.grid.
- .harbourCharts gets .webMercator.
- .appleMaps, .googlePlaces (the dev direct path) and .demo keep .aroundOrigin.

Why not move every source onto the fixed grid:
- (a) The origin grid's first sounding is centred on you. In the model that makes it cheaper in suburbs and the countryside: first bearing 1 vs 3–8. ChartTests.testTheCountrysideIsChartedInOneSounding (:254-261) asserts 1 request and a 10 km sound radius. On fixed tiles the same countryside leaves the readout at the distance to your z10 tile's edge (1.5 km in the Edinburgh-latitude model).
- (b) The demo depends on one never-full sounding charting the whole disc (DemoPubProvider, PubProviders.swift:198-209; traits .demo, Chart.swift:208). On fixed tiles its readout ("5.4 sea miles") would change with where Leith sits in its z10 tile, and so would CI's shots.
- (c) About 25 ChartTests record .root, and README/plan quote origin-grid request counts.
- (d) Apple is likely off the plate in release (docs/google.md section 4(a), the owner's call pending), and direct Google is development-only. Moving them buys nothing for release.

How the origin grid stays the same (the safety argument):
- Every geometry call in Chart goes through rect(tile). On .aroundOrigin, rect is `ChartRect(minX: t.minX, minY: t.minY, width: t.side, height: t.side, coverRadius: t.coverRadius)`, so distance, corners, centre and side are the same double expressions as today.
- roots == [.root].
- area(for:) is identical, with square = nil.
- The query shape and the vouch default are derived from nearestFirst, exactly as today: Google and the demo get the circle and the vouch, Apple the square.
- Evidence: the prototype runs all 60 ChartTests unchanged with 0 failures.

Privacy (the owner's standing ask): the origin grid sends the exact origin as the first query's centre to Apple and to Google direct (Chart.swift:275-278). Moving Apple is a one-word change (`grid: .webMercator` on .appleMaps), but its request counts would need measuring again. That's an open question, not part of this design.

== 3. Tile math (new file BinnacleCore/Sources/BinnacleCore/ChartGrid.swift, platform-free) ==
```swift
/// Which squares a chart is laid out in.
public enum ChartGrid: Hashable, Sendable {
    case aroundOrigin   // 20 km down to 156 m round the origin (Apple, Google direct, demo)
    case webMercator    // Web Mercator z/x/y, zoom 10–17: one grid for every phone (the harbour's charts)
}
/// What bounds one search.
public enum QueryShape: Hashable, Sendable { case circle, square }

public struct MercatorTile: Hashable, Comparable, Sendable, CustomStringConvertible {
    public static let minZoom = 10      // server/src/rules.js:70
    public static let maxZoom = 17      // server/src/rules.js:71
    public static let maxLatitude = 85.05112877980659
    public let z: Int, x: Int, y: Int
    public init?(z: Int, x: Int, y: Int)          // 0 ≤ x, y < 2^z
    public init?(square: String)                  // "z/x/y", no leading zeros, as charts.js:63-72
    public static func containing(_ c: Coordinate, zoom z: Int) -> MercatorTile {
        let n = Double(1 << z)
        let phi = min(max(c.latitude, -maxLatitude), maxLatitude) * .pi / 180
        let fx = (c.longitude + 180) / 360 * n
        let fy = (1 - log(tan(phi) + 1 / cos(phi)) / .pi) / 2 * n
        let top = (1 << z) - 1
        return MercatorTile(z: z, x: min(top, max(0, Int(fx.rounded(.down)))),
                                  y: min(top, max(0, Int(fy.rounded(.down)))))!
    }
    // The same formulas as server/src/google.js:38-47 (tileLng, tileLat, tileBounds)
    public var west: Double  { Double(x) / Double(1 << z) * 360 - 180 }
    public var east: Double  { Double(x + 1) / Double(1 << z) * 360 - 180 }
    public var north: Double { atan(sinh(.pi * (1 - 2 * Double(y) / Double(1 << z)))) * 180 / .pi }
    public var south: Double { atan(sinh(.pi * (1 - 2 * Double(y + 1) / Double(1 << z)))) * 180 / .pi }
    public var children: [MercatorTile]   // (z+1, 2x+i, 2y+j), i, j ∈ {0, 1}
    public var parent: MercatorTile?      // (z-1, x/2, y/2)
    public static func < (a: Self, b: Self) -> Bool { (a.z, a.y, a.x) < (b.z, b.y, b.x) }
    public var description: String { "\(z)/\(x)/\(y)" }   // the wire's "square"
}

/// A square's extent in a chart's metres. On the origin grid it's a TileKey's
/// square to the bit; a Mercator tile is an axis-aligned rectangle a hair off square.
public struct ChartRect: Hashable, Sendable {
    public var minX, minY, width, height, coverRadius: Double
    public var maxX: Double { minX + width }
    public var maxY: Double { minY + height }
    public var side: Double { max(width, height) }
    public var area: Double { width * height }
    public var centre: ChartPoint { ChartPoint(x: minX + width / 2, y: minY + height / 2) }
    public var corners: [ChartPoint]
    public func distance(to p: ChartPoint) -> Double   // as TileKey.distance, with width/height
    public func contains(_ p: ChartPoint) -> Bool
}

extension TileKey {
    /// This tile is `other` or lies inside it.
    public func isWithin(_ other: TileKey) -> Bool {
        guard level >= other.level else { return false }
        let s = level - other.level
        return ix >> s == other.ix && iy >> s == other.iy
    }
}
```
The prototype's tile math matches the server's fixture square "15/16095/10207" (server/tests/fixtures/charts.json; docs/harbour-api.md lines 276-338) to 1e-12.

The app sends only "z/x/y". The Worker works out the rectangle itself, so the app's rounding can never change what Google is asked.

The rectangle in the chart frame is exact. ChartFrame is linear in latitude and longitude (Chart.swift:89-95), so frame.point(SW) and frame.point(NE) give an axis-aligned rectangle.

Keys: a Mercator chart reuses TileKey(level: z − 10, ix: x, iy: y). The quadtree arithmetic is the same: children at :120-123; parent at :125, nil at level 0, which is z10. So Need, AppModel.inFlight and soundingTasks (AppModel.swift:178-179) and every test helper keep working. TileKey's own geometry (:107-139) is origin-only: Chart must never call it on a Mercator key. That is the reason every geometry call goes through rect().

Identity, checked by a test: MercatorTile.minZoom + Survey.finestLevel == MercatorTile.maxZoom (10 + 7 = 17).

== 4. Chart changes (Chart.swift) ==
```swift
public struct SourceTraits {        // :171-209, fields added
    public var grid: ChartGrid       // default .aroundOrigin
    public var shape: QueryShape     // default nearestFirst ? .circle : .square  (today's reading at :425)
    public var vouches: Bool         // default nearestFirst                     (today's behaviour at :299)
    public init(cap: Int, nearestFirst: Bool, requestsPerSounding: Int, ring: Double = Survey.ring, inFlight: Int = 1,
                grid: ChartGrid = .aroundOrigin, shape: QueryShape? = nil, vouches: Bool? = nil)
    /// The harbour's charts: Text Search over one Mercator tile, 20 a page
    /// (server/src/rules.js:66), nearest-first by request, but vouching for
    /// nothing (section 6). One at a time, no ring: every call is billed and
    /// counted on the server.
    public static let harbourCharts = SourceTraits(cap: 20, nearestFirst: true, requestsPerSounding: 1, ring: 0,
                                                   inFlight: 1, grid: .webMercator, shape: .square, vouches: false)
    /// Full: the source had more (`more`), or a request came back with its most.
    public func isFull(_ counts: [Int], more: Bool) -> Bool { more || counts.contains { $0 >= cap } }
}
public struct SoundingArea {        // :212-219, one field added
    /// The Web Mercator tile to send the Worker; nil on the origin grid.
    public var square: MercatorTile? = nil
}
public struct Chart {
    public struct Disc {             // :252-259
        public var centre: ChartPoint
        public var radius: Double
        /// The square the search was bounded by, when that bound was the square itself.
        public var within: TileKey? = nil
        public func covers(_ tile: TileKey, _ r: ChartRect) -> Bool {
            if let within, !tile.isWithin(within) { return false }
            return r.corners.allSatisfy { $0.distance(to: centre) <= radius }
        }
        public func touches(_ tile: TileKey, _ r: ChartRect) -> Bool {
            if let within, !(tile.isWithin(within) || within.isWithin(tile)) { return false }
            return r.distance(to: centre) < radius
        }
    }
    /// [.root] on the origin grid; on the Mercator grid, every z10 tile touching the disc.
    public let roots: [TileKey]
    public func rect(_ tile: TileKey) -> ChartRect          // origin: TileKey's own values; Mercator: frame.point(SW/NE)
    public func mercatorTile(_ tile: TileKey) -> MercatorTile?   // nil on the origin grid
    func touchesChart(_ tile: TileKey) -> Bool { rect(tile).distance(to: ChartPoint(x: 0, y: 0)) <= Survey.radius }
    /// The chart's first sounding: .root, or the z10 tile holding `here`.
    func firstTile(from here: Coordinate) -> TileKey
}
```
Edits inside Chart, by line:
- init (:261-269): compute roots. For Mercator, take MercatorTile.containing at the NW and SE corners of the disc's bounding box (frame.coordinate(±R, ±R)) at zoom 10, enumerate x and y, and keep the tiles whose rect is within Survey.radius of (0,0).
- area(for:) (:275-278): `let r = rect(tile)`; centre = frame.coordinate(r.centre); radius = (tile == .root && grid == .aroundOrigin) ? Survey.radius : r.coverRadius; side = r.side; square = mercatorTile(tile).
- record (:299-304): becomes `if traits.nearestFirst && traits.vouches { c = rect(tile).centre; …; Disc(centre: c, radius: last − 1, within: traits.shape == .square ? tile : nil) }`.
- finestTile(at:) (:324-330): on Mercator, `MercatorTile.containing(frame.coordinate(p), zoom: 17)` → TileKey(level 7, x, y).
- isCharted / isChartedForEveryQuery (:351, :365): `$0.covers(tile, rect(tile))`.
- wanted (:391-419):
  - the guard becomes `touchesChart(tile), rect(tile).distance(to: p) <= radius`;
  - the tooBig test becomes `rect(tile).side > max(Survey.coarsestUseful * radius, Survey.probeSide * (grid == .webMercator ? Survey.mercatorProbeSlack : 1))`;
  - `for r in roots { visit(r, density: 0) }` replaces visit(.root);
  - the sort uses rect distance.
- queryArea (:423-426): switch on shape. .circle → π r² (r = Survey.radius for the origin root, else rect.coverRadius). .square → rect.area.
- density (:430-437): look up the disc by `rect(tile).centre`, and use area `disc.within == nil ? πρ² : min(πρ², rect(tile).area)`.
- need (:444): `if soundings == 0 { return Need(radius: nil, underfoot: [firstTile(from: here)], firm: [], ahead: []) }`.
- soundRadius (:457-485): `roots.forEach(visit)`; rect distances; `vouched.contains { $0.touches(tile, r) }`.
- ChartPolicy (:545-593), Need (:515-542), SurveyBudget, ChartFrame and Survey.radius/reach/underfoot/emptyFirm/emptyDrift/maxAge: unchanged.

== 5. Roots, and a disc that straddles z10 tiles ==
- Roots are only the tops of the quadtree. A root costs a request only when the need reaches it.
- The first sounding is the z10 tile under you. In the countryside that charts most of the disc in one request; in a town it gives a density. Measured against a first sounding at z12: z10 is as cheap or cheaper in every row, and z12 cost 6–7 for a late-night suburb where z10 cost 1.
- How many roots touch the 10 km disc (400 origins each):
  - 51.5° N: 1 root 9×, 2 roots 102×, 3 roots 59×, 4 roots 230×.
  - 55.95° N: 1 root 2×, 2 roots 56×, 3 roots 70×, 4 roots 272×.
  - 70° N: 4 to 9 roots.
  - 78.2° N: 9 to 14 roots.
- After the first sounding, wanted() visits each root the need disc reaches. tooBig takes it down to the zoom the radius warrants, so a need of 550 m that crosses a root edge sounds z15 or z16 tiles there, never another z10.
- Not handled (already true today): ChartFrame breaks across ±180° longitude (Chart.swift:89-95), so a disc over the antimeridian gets wrong roots.

== 6. Sizes against the survey's metre thresholds ==
East-west side in chart metres (111,195 m/° × cos φ / 2^z × 360). The prototype's SIZE rows give the same figures:
- 0°: z10 39.1 km, z15 1,222 m, z16 611 m, z17 305 m.
- 45°: z10 27.6 km, z15 864 m, z16 432 m, z17 216 m.
- 51.5° (London): z10 24.3 km, z15 760 m, z16 380 m, z17 190 m.
- 55.95° (Edinburgh): z10 21.9 km, z15 684 m, z16 342 m, z17 171 m.
- 58.98° (Kirkwall): z10 20.1 km, z15 630 m, z16 315 m, z17 157 m.
- 66.56°: z10 15.5 km, z15 486 m, z17 121 m.
- 70°: z10 13.4 km, z15 418 m, z17 104 m.
- 78.2°: z10 8.0 km, z15 250 m, z17 62 m.

Tiles are square to within about 0.2% (Edinburgh's z10 is 21,888 × 21,930 m), so rect.side = max(width, height).

How each threshold carries over:
- **probeSide (625 m).** On the origin grid it is exactly level 5. On Mercator the bare metre rule picks the coarsest zoom no wider than 625 m, which is z16 (302–380 m) everywhere in Britain, because z15 there is 630–760 m. I add mercatorProbeSlack = √2: a tile up to 884 m counts as a probe, which gives z15 in Britain and z16 at the equator, i.e. the zoom nearest 625 m in ratio. Measured over the modelled evening (sounding requests, slack √2 against none):
  - Edinburgh: 17 against 24 with 1 in 3 open; 34 against 37 with all open.
  - London: 17 against 29 with 1 in 3 open.
  - Tromsø: 23 against 36 with 1 in 3 open.
  - The worst row is equal (90 against 90).
  - Some first bearings are 2 dearer (Edinburgh centre with all open: 7 against 5).
- **coarsestUseful (2.5) and splitAt (1.0 × cap).** Unchanged. They are continuous rules and apply as they are. queryArea becomes the tile's ground area, as Apple's square already is.
- **The 156 m floor** becomes z17, the server's maxZoom: 62 to 305 m depending on latitude. .floor still means "the finest tile, still full, taken as charted". In Britain it is 151–190 m, near today's. At 35° it is 250 m and at the equator 305 m, so a full z17 there can hide pubs on a busy street (open question).
- **Survey.radius, reach, underfoot (100 m), emptyFirm/emptyDrift (2 km), ring (0 for the Worker), maxAge.** No change.

== 7. Certifying a disc: the vouch, and why the Worker source turns it off ==
Today's rule (Chart.swift:299-304, :255-257) holds when two things are true. First, the source returns the N places nearest to the point the disc is centred on. Second, the disc lies inside the area searched: true for Nearby's circle round the square, since the farthest result lies inside the circle.

For the Worker's rectangle:
- (a) **Clipping.** The disc is not inside the rectangle once its radius passes half the side. The CLIP prototype test shows it: 20 results near a z12 tile's corners give a 3,642 m disc on a 5,471 m tile, and the unclipped rule then calls a neighbouring z15 tile charted though it was never searched ("neighbour charted: true"). The clipped rule (Disc.within) says false.
- (b) **The ranking point.** Google's Text Search page (fetched 19 December 2026) says only "You can set rankPreference to RELEVANCE or DISTANCE (rank results by distance)". It doesn't say from what point. It also says "The list of places returned is not guaranteed to be consistent for identical requests" and "returns a maximum of 60 results across all pages, although this limit is subject to change". So page 1 may be the 20 nearest of a relevance-limited set. docs/google.md section 6 already lists "How Text Search ranks by distance inside a rectangle" as unknown.
- (c) **It hardly helps on fixed tiles.** The tile's middle is rarely near you. VOUCH rows, Edinburgh model, 3 origins × 2 open fractions × 41 steps:
  - no vouch: 0 wrong picks of 246, 153 requests with ordered answers (152 with unordered);
  - vouch (clipped) with ordered answers: 0 wrong, 150 requests;
  - vouch with answers in no order: 30 wrong, 94 requests.

So .harbourCharts sets vouches: false (my default). The Worker source certifies only through complete answers (not full) and ancestors, which doesn't depend on Google's order. Disc.within is built anyway, so the vouch can only ever be turned back on clipped. A live test would decide that: sound one dense z13 with openNow false, then its children and grandchildren, and check whether page 1 equals the 20 nearest of the union to the rectangle's midpoint.

== 8. Fullness from `returned` and `more` ==
The Worker answers {places, returned, more} (server/src/google.js:183-213; docs/harbour-api.md line 338). Rule: full = more || returned >= cap (SourceTraits.isFull).
- returned < 20 and no `more`: complete.
- `more` true: saturated, whatever the count. This also covers short pages that carry a token.
- returned == 20 with no `more`: treated as full (my conservative default; Google's page doesn't promise a token whenever more exist). The cost is an occasional split.
- `returned` counts places before the Worker drops shut or nameless ones (as GooglePlaces.Answer does today, :69-76), so a page of 20 with drops is still full.
- `more` keeps the rule right even if the server's pageSize (rules.js:66) ever changes.
- For Google direct, `more` is always false, so isFull equals today's rule.

== 9. SoundingArea, Sounding and the provider contract ==
- SoundingArea.square (above) is the Worker's whole request: {"square": area.square!.description, "openNow": …}. A charts provider given square == nil throws, which would be a programming error. The grid follows the provider's traits, so it can't happen in practice.
- Sounding (PubProviders.swift:6-19) gets `var more = false`. AppModel.swift:1119-1121 becomes `traits == .appleMaps ? observedCap.isFull(answer.counts) : traits.isFull(answer.counts, more: answer.more)`.

== 10. AppModel touch points (for the client part) ==
- :907-909 budget(for:). Today it maps anything not Google to Apple's budget. Add `.harbourCharts → SurveyBudget(perSurvey: 40, perMinute: 10, perNight: 120)`. The server counts sounds and times together (docs/harbour-api.md line 366), so the times calls must draw from the same minute and night.
- :1207 refund. Today anything not .googlePlaces is refunded on any failure. The server counts a call before asking Google, so 502/503 are spent. 429 rate_limited and 400/422 aren't counted, and never-reached failures aren't either.
- :1335 readout. Show the request count for .harbourCharts too.
- :1134 and :1200 DEBUG logs print `tile.description` as public. A Mercator key carries absolute x/y, which locates you to about 170–340 m in the device log, so log the level only, or mark it private.
- :996 Chart(...traits: provider.traits): unchanged; the grid follows the traits.

== 11. Requests against 120 a night and 10 a minute (model, sounding requests only) ==
Setup: the city in ChartTests (Towns.city, about 700 places) re-centred at four latitudes, plus Towns.country. Answers are open-only. The recommended setup is fixed tiles, z10 first, slack √2, no vouch. Each line gives first bearing / 2 km walk with the firm disc all the way / 2 km walk underfoot only, then one pick. The origin grid with an open-only circle is shown for comparison.
- Edinburgh centre:
  - all open: 7/11/10 (origin grid 7/27/19)
  - 1 in 3 open: 5/9/4 (origin grid 5/32/20)
  - 1 in 50 open: 1/7/3 (origin grid 1/0/0)
- Edinburgh suburb:
  - all open: 7/5/3 (origin grid 1/4/3)
  - 1 in 3 open: 7/6/4 (origin grid 1/1/1)
- Countryside at Edinburgh's latitude: 1/5/3 (origin grid 1/0/0).
- London centre: all open 6/14/10; 1 in 3 open 3/12/5.
- Tromsø centre: all open 10/9/8; 1 in 50 open 1/14/5.
- Lisbon centre: all open 9/15/11.

The chart's pick matched the truth at every step of every walk on fixed tiles (0 wrong). That held with answers in no order too, because there is no vouch.

An evening: four stops 1 km apart, 75 minutes at each, a fresh pick on leaving each stop, underfoot only otherwise.
- With 4-hour charts: fixed tiles 2–41 sounds, origin grid 2–48.
- With 30-minute charts (the Google-terms lean in docs/google.md section 3): fixed tiles 12–90, origin grid 12–88.

Add times calls: about one per pick plus one per 250 m walked, so about 25 for that evening, one call each whether it asks walk, drive or both. The worst night is then about 66 with 4-hour charts and about 115 with 30-minute charts in a dense centre with everything open. So the 120 cap binds only with 30-minute charts.

Most soundings in any 60 s (at 1 s a request): 7 in Britain and 10 at Tromsø. A first bearing that needs 9–10 sounds plus a times call meets 429. The existing cut-short pick handles that (Survey.firstPickWait, Chart.swift:64; ChartTests.testAPickCutShort…, :678-711). The phone counts a sliding minute, which is stricter than the server's UTC minute, but latency jitter can still land 11 calls in one server minute, so the client should honour retryAfter.

== 12. What stays unchanged ==
Apple Maps, Google direct and the demo: grid, squares, first sounding, vouch, query areas, request counts. Also every existing ChartTests test, ChartPolicy, Need, Reopening and SurveyBudget's logic. Survey.radius, reach, underfoot, emptyFirm/emptyDrift, ring and maxAge stay as they are. GooglePlaces.swift is untouched.

### Tests to add

- Keep every existing ChartTests test unchanged. Together they show the origin grid is untouched: the prototype ran all 60 with 0 failures.
- MercatorTileTests.testTheFixturesSquareHasTheServersCorners: read server/tests/fixtures/charts.json the way HarbourWireTests finds wire.json (HarbourWireTests.swift:27-38). Check that MercatorTile(square: requests.sound.square) has west/south/east/north equal to the rectangle in docs/harbour-api.md (55.97379820507658, -3.175048828125 / 55.979945357882315, -3.1640625) to 1e-12, and that containing(55.9761, -3.1702, zoom 15) gives the same tile.
- MercatorTileTests.testZoomOneBoundsMatchTheServer: z1 x0 y1 gives low (-85.05112877980659, -180) and high (0, 0), as server/tests/charts.test.js:400-401.
- MercatorTileTests.testSquaresParseAsTheServerDoes: "15/16095/10207" round-trips through description. "15/016095/10207", "15.16095.10207" and "15/32768/10207" give nil (charts.test.js:211-218).
- MercatorTileTests.testChildrenAndParentNest: the four children tile the parent exactly (shared edges are equal doubles), and containing(c, z+1).parent == containing(c, z).
- MercatorTileTests.testContainingClampsAtTheEdges: longitude 180 gives x = 2^z − 1; latitude 89 gives y = 0; latitude −89 gives y = 2^z − 1.
- MercatorTileTests.testTheFloorIsTheServersMaxZoom: MercatorTile.minZoom + Survey.finestLevel == MercatorTile.maxZoom.
- ChartGridTests.testTheOriginGridIsBitForBitTodays: for .appleMaps, .googlePlaces and .demo, roots == [.root]. For a set of keys, chart.rect(t) equals (t.minX, t.minY, t.side, t.side, t.coverRadius); area(for:).square is nil; area(for: .root).radius == Survey.radius.
- ChartGridTests.testRootsAreTheZoomTenTilesTouchingTheDisc: at Edinburgh every root's rect is within 10 km of the origin. Every point on a 10 km ring (360 samples) lies in some root. The count is 1–4 at 51–60° N and at least 4 at 70° N.
- ChartGridTests.testTheFirstSoundingIsTheZoomTenTileUnderYou: on a new .harbourCharts chart, need().underfoot == [TileKey(level 0, x, y of containing(origin, 10))].
- ChartGridTests.testEverySquareAskedIsOneTheServerTakes: over a walk through a FakeWorker city, every area(for:).square has 10 ≤ z ≤ 17 and parses back from its description.
- ChartGridTests.testUnderfootProbesAreTheZoomNearestTheProbeSide: with nothing known, the underfoot squares are z15 at 51.5°, 55.95° and 58.98° N, and z16 at the equator.
- ChartGridTests.testAFullZoomSeventeenIsTheFloor: a full answer for a level-7 Mercator tile gives .floor, and no wanted tile is ever finer than level 7.
- ChartGridTests.testFullIsMoreOrAPageOfTwenty: isFull([19], more: false) is false. isFull([20], false) is true. isFull([4], true) is true, using the fixture's responses.sound (returned 4, more true). For .googlePlaces, isFull(counts, more: false) equals today's rule.
- ChartGridTests.testTheHarbourSourceVouchesForNothing: recording a full .harbourCharts answer leaves chart.vouched empty, and the tile is .saturated.
- ChartGridTests.testAVouchedDiscNeverReachesPastItsSquare: traits with vouches: true and shape .square. Record 20 pubs near a z12 tile's corners as full, then check that the z15 tile just east of the shared edge's middle is not charted. As a regression note, the same setup with shape .circle reports it charted (shown in the prototype's CLIP row).
- ChartGridTests.testTheChartsPickMatchesTheTruthOnFixedTiles: a FakeWorker (rectangle, open-only, cap 20, `more`) in two modes: ordered from the tile's middle, and in no order (FakeSource.scramble). Walk 21 steps in the city at Edinburgh, London and Tromsø latitudes with all open, 1 in 3 and 1 in 50. The pick equals the truth at every step.
- ChartGridTests.testTheGroundUnderfootIsAlwaysChartedOnFixedTiles: the Mercator twin of ChartTests.testTheGroundUnderfootIsAlwaysCharted (:199-212).
- ChartGridTests.testTheSoundRadiusOnFixedTiles: after a survey, every pub within soundRadius − 20 m is charted, and soundRadius is at least needRadius.
- Add FakeWorker to ChartTests' helpers, beside FakeSource (ChartTests.swift:7-39).
- Add a SurveySimulation row "Harbour charts (Text Search, open now, fixed tiles)" and an evening simulation (four stops, 4-hour and 30-minute charts, most in a minute). Both print only with SURVEY_SIM=1, as testRequestCounts does (:1131-1157).

### Risks

- All the request counts come from invented towns, a guessed open fraction (all, 1 in 3, 1 in 50), and an assumption that Google returns every open pub inside the rectangle. A live test may move them a lot.
- Text Search's recall inside a rectangle is unknown. With openNow, places with no hours aren't returned at all (Google: "Places that don't specify opening hours … are returned if you set this parameter to false"). And "complete" depends on Google sending every match when it sends fewer than 20.
- TileKey is reused with absolute x/y on the Mercator grid. TileKey's own geometry (Chart.swift:107-139) is wrong for those keys, so any new code that calls tile.side or tile.distance instead of chart.rect(tile) fails silently. Mitigation: route all geometry through rect(), add the walk tests, and put an 'origin grid only' doc comment on TileKey's geometry.
- Privacy in debug logs: AppModel.swift:1134 and :1200 log tile.description as public. On the Mercator grid that is an absolute tile, which locates the user to about 170–340 m.
- The floor at low latitudes: z17 is 250 m at 35° and 305 m at the equator, against 156 m today. A full z17 there is taken as charted and can hide pubs. The server refuses z18 (rules.js:71).
- Fixed tiles cost more than the origin grid for a first bearing in suburbs and the countryside (3–8 against 1 in the model). The sound-radius readout will also often be smaller (the distance to the z10 tile's edge), so 'Surveyed … round you' figures shrink with the Worker source.
- Budget mismatch with the server:
  - The phone's night turns at 06:00 local (ServiceRules.nightKey; AppModel.swift:1001-1006), the server's at 12:00 UTC (server/src/common.js:88-89).
  - The server's minute is UTC-aligned and also counts times calls.
  So the phone can believe it has room the server won't give. The client must honour 429 retryAfter, and the times calls must draw from the survey's budget.
- With 30-minute charts (the Google-terms lean), a dense evening nears the 120 cap (about 90 sounds plus about 25 times calls in the model).
- Open-only answers make a chart blind to pubs that open during its life. That is the openNow policy's concern, outside this part, but it interacts with maxAge.
- rect() calls atan and sinh on every visit in wanted() and soundRadius(). The cost is small (the prototype's simulations ran in seconds on Linux in debug), but a per-chart cache is easy if a phone shows it.

### Open questions

- Should Apple Maps move to the fixed grid too, if it stays in release? Today its first query's centre is the exact chart origin (Chart.swift:275-278). It's a one-word change (grid: .webMercator), but Apple's request counts would need measuring again. Direct Google is development-only, so this design leaves it be.
- Turn the vouch on for the Worker after a live test? Spec: sound a dense z13 with openNow false, then its 4 children and 16 grandchildren, and compare page 1 with the 20 nearest of the union to the rectangle's lat/lng midpoint. Until then it stays off (my default).
- The low-latitude floor: accept z17 (305 m at the equator), let the server take z18 where z17 is wider than about 200 m, or have the Worker fetch page 2 for a full z17 square (one more billed request)?
- returned == 20 with no `more`: kept as full (conservative). A live test of whether Google always sends a token when more exist would allow calling it complete.
- The probe slack (√2, giving z15 in Britain) is my default from the model. The plain metre rule (z16 in Britain) is the simpler alternative, at up to about 40% more requests in the 1-in-3-open evening.
- On the fixed grid, tile states are absolute and could carry across charts on .leftChart and .spent, saving re-soundings. That would hold Google-derived 'complete' judgements past one chart, which ties into the 30-minute retention reading. Not in this design.
- Times calls share the server's 10 a minute and 120 a night with sounds. Should the client fold RouteBudget into the survey's budget, or give times a reserved share (for example 2 a minute)?
- Add the finding that Google's Text Search page doesn't say which point DISTANCE ranks from (fetched 19 December 2026) to docs/google.md section 6.

## The client, its token and the wire

### In short

Design for the charts client, its token and the wire. Nothing has been edited.

**Core (platform-free, tested on Linux)**
- A new file, `BinnacleCore/Sources/BinnacleCore/ChartsAPI.swift`, holds:
  - the paths, and limits mirrored from the server;
  - `ChartsAPI.Square`, the "z/x/y" tile, zoom 10 to 17;
  - the sound and times bodies, with the origin snapped to whole thousandths of a degree;
  - the trimmed answers, read leniently (a bad place is dropped, not the whole answer), and turned into `[Pub]` with the same `"google:"` ids the development path gives (GooglePlaces.swift:89);
  - the charts token message, `"binnacle charts v1" 0x00 <installId> 0x00 <time>` (73 bytes for a 43-character install ID), and a token-shape check;
  - its own `ErrorCode` list, equal to charts.json's 18 codes;
  - `ChartsReply`, `ChartsFailure` and `ChartsRetry`: what each status and code means, whether the Worker counted the call, and when to try again;
  - `ChartsMeter`, which mirrors the Worker's per-phone counts: 10 a UTC minute and 120 a night turning at 12:00 UTC, sounds and times together.
- Small additions to existing core types:
  - `SurveyBudget.hold(until:)` and `RouteBudget.hold(until:)`, so a server's `retryAfter` holds the survey and the routes;
  - two optional fields on `Pub`: `mapsURL` and `attributions`.

**App (new folder `Binnacle/Charts/`)**
- `ChartsClient`: a stateless wire client like HarbourClient, with its own ephemeral URLSession. It never sends a harbour token, and sends nothing while HarbourEndpoint has the placeholder address.
- `ChartsVault`: the Keychain items `charts.key` and `charts.token`, this device only, on their own queue, apart from the harbour's items.
- `ChartRoom`: one actor per process. It makes a second install key on first need (an App Attest key later) and registers it with `POST /v1/install`. It mints the token, re-registering once on `install_unknown` and signing again once on `proof_invalid`. It renews the token only when under 120 s are left, because the server caps every token at 12:00 UTC: renewing an hour early, as the harbour does, would waste one of the key's 3 tokens a day. It gets a new token once on a 401, applies the meter and the server's holds, and gives back the meter count for calls the Worker didn't count.

**Errors**
- Every charts failure reaches the survey as one new case, `PubSourceError.charts(ChartsFailure)`. One new branch in `AppModel.soundingFailed` refunds the survey budget when the Worker didn't count the call. It holds the survey until the server's `retryAfter`, with jitter, or falls back to today's back-off.

**What stays exactly as it is**
- Apple Maps, the demo, the development direct-Google path, and everything in the harbour.
- The Worker provider is chosen only when the endpoint is real and Google Places is the chosen source. A pasted development key still wins.

**Claude's defaults, labelled as such, for the owner to change:** the 120 s token margin, the 1-hour pause after `not_configured`, `attest_required` or `upgrade`, the jitter spreads, the meter kept in memory only, asking times only for the passage in use, and sending a leave for a key left over from an earlier install.

### The design

All file:line references are to the tree as read on 19 December 2026. Every choice marked "Claude's default" can be changed by the owner. None of them is a rule.

#### 0. What the server expects (as read)

**Token**
- `POST /v1/charts/token` takes the same body as `POST /v1/token` (keys.js:95-101, `proofBody`). The proof covers `binnacle charts v1\0<installId>\0<time>` (keys.js:114; charts.js:49 passes `'charts'`).
- Install keys are refused with 403 `attest_required` unless `CHARTS_INSTALL_KEYS === 'true'`, and always under `ATTEST=required` (charts.js:37; keys.js:118). Nothing is claimed before that refusal.
- The token answers `{token: "c1.<payload>.<mac>", expiresAt}`. It expires at `min(now+14h, next 12:00 UTC)` (charts.js:52; rules.js:17,45). Its shape is `^c1\.[A-Za-z0-9_-]{1,512}\.[A-Za-z0-9_-]{43}$` (tokens.js:17).
- A key gets 3 tokens a UTC day, then 429 with `retryAfter` running to 00:00 UTC (keys.js:181; rules.js:20).
- `GOOGLE_PLACES_KEY` and `TOKEN_KEY` are checked before anything else, so a missing secret answers 500 `not_configured` and claims no token (charts.js:24-27).

**Sound**
- `POST /v1/charts/sound {square:"z/x/y", openNow}`: no leading zeros, `x, y < 2^z`, else 400. Zoom outside 10–17 is 422 `rule` (charts.js:63-72).
- The answer is `{places:[{id,name,latitude,longitude,address?,rating?,ratingCount?,isOpen?,closesAt?,opensAt?,type?,types?,googleMapsUri?,attributions?:[{provider,providerUri?}]}], returned, more}`. `id` comes without `"google:"` (google.js:183-213; harbour-api.md:313-339).

**Times**
- `POST /v1/charts/times {origin:{latitude,longitude}, place, modes}`.
- The origin must be whole thousandths: `|v·1000 − round(v·1000)| ≤ 1e-6`, else 400 (charts.js:76-87).
- `place` matches `^[A-Za-z0-9_-]{1,512}$` (charts.js:90). `modes` is 1–2 of `walk`/`drive`, no repeats (charts.js:94-98).
- The answer is `{walk?: {seconds,metres}|null, drive?: ...}`, only the modes asked. `null` means no route (charts.js:177; google.js:217-224).

**Limits**
- Per phone, 10 a UTC minute and 120 a night, the night being `saltDay = floor((t − 43200)/86400)` (charts.js:105-124; common.js:88).
- A call is counted before the soft cap and before Google is asked. So `charts_spent` and Google failures count; body refusals and 429s don't (charts.js:100-104, 159-160, 173-174).

**Errors**
- Bodies are `{error, retryAfter?, field?, serverTime?}`, and `Retry-After` is set whenever `retryAfter` is (http.js:35-39).
- 502 `charts_unavailable` has `retryAfter` 30, or none for a 4xx from Google that waiting won't mend (google.js:106-160).
- 503 `charts_spent` has `retryAfter` to midnight Pacific or 60 s (charts.js:150; google.js:149-153).
- 503 `harbour_closed` comes from D1 failures (worker.js:129-131). `CLOSED` leaves the charts open (worker.js:36).
- 426 `upgrade` comes from `MIN_CLIENT` (worker.js:86,149-154).
- The full list is charts.json `errorCodes`, 18 codes (server/tests/fixtures/charts.json:4-23).

**Leave**
- `POST /v1/leave`, signed over `binnacle leave v1` by any key, install keys included (keys.js:118 exempts `leave`), deletes that key (keys.js:222-254). A `c1.` token on leave is simply ignored (keys.js:449-457), so the charts client sends none.

**Places in today's app that hang on these choices**
- `Pub.id` carries the `"google:"` prefix (GooglePlaces.swift:89).
- `Pub.Source(pubID:)` derives the source from that prefix (Pub.swift:11-13). That feeds `EarnedBadge.pubSource` (Badges.swift:163), the cards' Google credit (Keepsakes.swift:240) and Rendezvous' `query_place_id` (Rendezvous.swift:101-103).
- Per-place third-party `attributions` are shown nowhere today. The development path doesn't even ask for them (GooglePlaces.swift:9-20).
- The only attribution today is the Google Maps logo credit on cards (CardSheet.swift:372ff, Rendezvous.swift:44).

#### 1. Core: `BinnacleCore/Sources/BinnacleCore/ChartsAPI.swift` (new)

It sits apart from `HarbourAPI`. `HarbourAPITests` checks that no harbour body carries a coordinate (HarbourAPI.swift:5-8), while charts times must carry the snapped origin. `HarbourWireTests` pins `HarbourAPI.ErrorCode` to wire.json (HarbourWireTests.swift:100), which doesn't list `charts_spent` or `charts_unavailable`.

```swift
import Foundation

/// The charts calls' bodies (docs/harbour-api.md, "Charts"), checked against
/// server/tests/fixtures/charts.json by ChartsWireTests. Times are whole seconds since 1970.
public enum ChartsAPI {
    public enum Path {
        public static let token = "/v1/charts/token"
        public static let sound = "/v1/charts/sound"
        public static let times = "/v1/charts/times"
        // Registering and leaving use the harbour's own calls with the charts key:
        // HarbourAPI.Path.install (and .challenge/.attest once App Attest is in), .leave.
    }

    // MARK: The token
    public typealias TokenRequest = HarbourAPI.TokenRequest     // the same body (keys.js:95)
    public typealias TokenResponse = HarbourAPI.TokenResponse

    /// "binnacle charts v1", 0, the install ID, 0, the time in decimal (keys.js:114).
    /// For an App Attest assertion, its SHA-256 is the client data hash.
    public static func tokenMessage(installId: String, time: Int) -> [UInt8] {
        HarbourAPI.signedMessage("binnacle charts v1", installId: installId, time: time)   // internal, HarbourAPI.swift:116
    }

    /// A charts token as the Worker mints it (tokens.js:17). Never a harbour "v1." token.
    public static func isChartsToken(_ s: String) -> Bool   // "c1." + 1–512 base64url + "." + 43 base64url

    /// Mint again with under this left. Not the harbour's hour (Harbour.swift:48): a charts
    /// token never runs past 12:00 UTC (charts.js:52), so renewing an hour early between
    /// 11:00 and 12:00 UTC would buy one that also ends at noon, spending one of the
    /// key's 3 tokens a UTC day (keys.js:181) for nothing.
    public static func needsToken(expiresAt: Date?, now: Date) -> Bool {
        guard let expiresAt else { return true }
        return expiresAt.timeIntervalSince(now) < ChartsRules.tokenMargin
    }

    // MARK: Sounding
    /// A chart square: a Web Mercator tile on the fixed grid, zoom 10–17 (charts.js:63-72).
    public struct Square: Hashable, Sendable, CustomStringConvertible {
        public let z: Int, x: Int, y: Int
        public init?(z: Int, x: Int, y: Int)      // nil outside ChartsRules.minZoom...maxZoom or 0..<2^z
        public init?(key: String)                 // parses "z/x/y", no leading zeros
        public var key: String { "\(z)/\(x)/\(y)" }
        public static func containing(_ c: Coordinate, zoom: Int) -> Square?   // standard slippy-map math
    }
    // If the survey half settles on its own fixed-grid tile type, SoundRequest takes that
    // instead; the wire needs only z, x, y and `key`.

    public struct SoundRequest: Encodable, Hashable, Sendable {
        public let square: String
        public let openNow: Bool
        public init(square: Square, openNow: Bool) { self.square = square.key; self.openNow = openNow }
    }

    public struct Attribution: Decodable, Hashable, Sendable { public var provider: String; public var providerUri: String? }

    public struct Place: Decodable, Hashable, Sendable {
        public var id: String                     // Google's place ID, no "google:" prefix
        public var name: String
        public var latitude: Double, longitude: Double
        public var address: String?
        public var rating: Double?
        public var ratingCount: Int?
        public var isOpen: Bool?
        public var closesAt: Int?, opensAt: Int?
        public var type: String?
        public var types: [String]?               // kept on the wire; the selection half decides whether to filter
        public var googleMapsUri: String?
        public var attributions: [Attribution]?
    }

    public struct SoundResponse: Decodable, Hashable, Sendable {
        public var places: [Place]                // a place that won't decode is dropped, not the answer
        public var returned: Int                  // what Google sent before trimming
        public var more: Bool
        // init(from:) decodes places as [Lossy<Place>].compactMap(\.value); `more` defaults to false.
        /// The pubs, as the rest of the app keys them.
        public var pubs: [Pub] { places.compactMap(\.pub) }
    }

    // MARK: Times
    public enum Mode: String, Codable, CaseIterable, Sendable {
        case walk, drive
        public init(_ p: PassageMode) { self = p == .foot ? .walk : .drive }
        public var passage: PassageMode { self == .walk ? .foot : .road }
    }

    /// The phone's fix in whole thousandths of a degree (about 60–110 m), the only form the
    /// Worker takes: a finer one is refused there, never snapped (charts.js:74-81).
    public struct Origin: Codable, Hashable, Sendable {
        public let latitude: Double, longitude: Double
        public init?(snapping c: Coordinate)      // nil if not finite; clamps to ±90/±180
        static func snap(_ v: Double, limit: Double) -> Double {
            let s = (min(max(v, -limit), limit) * ChartsRules.originStep).rounded() / ChartsRules.originStep
            return s == 0 ? 0 : s                 // never "-0"
        }
        public var coordinate: Coordinate { Coordinate(latitude: latitude, longitude: longitude) }
    }

    public struct TimesRequest: Encodable, Hashable, Sendable {
        public let origin: Origin
        public let place: String
        public let modes: [String]                // walk before drive, no repeats
        /// Nil for a pub that isn't Google's (Apple's never go to Google), an empty mode
        /// list, or a fix that isn't finite.
        public init?(from fix: Coordinate, to pub: Pub, modes: [Mode])
    }

    public enum Leg: Hashable, Sendable { case route(seconds: Int, metres: Int); case noRoute }
    public struct TimesResponse: Decodable, Hashable, Sendable {
        public var legs: [Mode: Leg]              // a mode asked but absent: not in the map
        // init(from:): for each Mode key, contains → decodeNil ? .noRoute : .route(...)
    }

    // MARK: Wire formats
    /// A Google place ID as the Worker takes it (charts.js:90).
    public static func isGooglePlaceID(_ s: String) -> Bool
    /// The Google place ID in a Pub's id, or nil for anything else.
    public static func placeID(of pub: Pub) -> String? {
        guard pub.id.hasPrefix(Pub.googlePrefix) else { return nil }
        let id = String(pub.id.dropFirst(Pub.googlePrefix.count))
        return isGooglePlaceID(id) ? id : nil
    }

    /// Every `error` a charts call can answer: exactly charts.json's errorCodes.
    public enum ErrorCode: String, Codable, CaseIterable, Sendable {
        case attestRequired = "attest_required", badRequest = "bad_request", chartsSpent = "charts_spent",
             chartsUnavailable = "charts_unavailable", fieldNotAllowed = "field_not_allowed",
             harbourClosed = "harbour_closed", installUnknown = "install_unknown",
             methodNotAllowed = "method_not_allowed", notConfigured = "not_configured",
             proofInvalid = "proof_invalid", rateLimited = "rate_limited", rule,
             serverError = "server_error", tokenExpired = "token_expired", tokenInvalid = "token_invalid",
             tokenMissing = "token_missing", tooLarge = "too_large", upgrade
    }
    // Error bodies decode as HarbourAPI.ErrorBody (HarbourAPI.swift:381-393), read with
    // ChartsAPI.ErrorCode(rawValue: body.error).
}

extension ChartsAPI.Place {
    /// As GooglePlaces.decodeAnswer makes it (GooglePlaces.swift:88-99), so the same pub found
    /// through the Worker or the development key has the same id, and the logbook, badges,
    /// cards and Rendezvous treat it alike. Nil without a valid ID, name or position.
    public var pub: Pub? {
        guard ChartsAPI.isGooglePlaceID(id), !name.isEmpty, latitude.isFinite, longitude.isFinite,
              abs(latitude) <= 90, abs(longitude) <= 180 else { return nil }
        return Pub(id: Pub.googlePrefix + id, name: name,
                   coordinate: Coordinate(latitude: latitude, longitude: longitude), address: address,
                   rating: rating, ratingCount: ratingCount, isOpen: isOpen,
                   closesAt: closesAt.map(HarbourClock.date), opensAt: opensAt.map(HarbourClock.date),
                   source: .googlePlaces, placeID: nil,              // the harbour still counts by Apple IDs (Pub.swift:30-32)
                   mapsURL: googleMapsUri.flatMap(Pub.httpsURL),
                   attributions: attributions?.map { Pub.Attribution(provider: $0.provider, url: $0.providerUri.flatMap(Pub.httpsURL)) })
    }
}

/// The Worker's numbers, mirrored (server/src/rules.js CHARTS, RULES.saltHour), plus the phone's own.
public enum ChartsRules {
    public static let perMinute = 10, perNight = 120              // rules.js:54-55
    public static let nightTurnsUTCHour = 12                       // rules.js:45
    public static let minZoom = 10, maxZoom = 17                   // rules.js:70-71
    public static let originStep = 1000.0                          // rules.js:73
    public static let tokenMargin: TimeInterval = 120              // Claude's default
    public static let offPause: TimeInterval = 3600                // Claude's default: not_configured, attest_required, upgrade
    public static let spentFallback: TimeInterval = 3600           // Claude's default: charts_spent with no retryAfter
    public static let limitSpread: TimeInterval = 5                // Claude's default jitter after rate_limited
    public static let closedSpread: TimeInterval = 300             // Claude's default jitter after spent/closed (as HarbourSchedule's 5 min)
}
```

**Reading a reply** (same file, next to it). The shape follows `HarbourReply` (HarbourAPI.swift:458-546) but stands apart, because `HarbourReply.classify` reads 500, 502 and 503 `charts_spent` all as `.noWord` (HarbourAPI.swift:513-520).

```swift
public enum ChartsHold: Hashable, Sendable { case phoneLimit, spent, closed, standing }
public enum ChartsOff: Hashable, Sendable { case notConfigured, attestRequired, upgrade }

public enum ChartsFailure: Error, Hashable, Sendable {
    case notOpen                             // HarbourEndpoint is the placeholder: nothing was sent
    case offline                             // never reached the Worker (PubSource.neverReached codes)
    case held(until: Date, ChartsHold)       // rate_limited (or the phone's meter), charts_spent, harbour_closed / 1027 page, or a hold the room already stands under
    case unavailable(retryAt: Date?)         // 502 charts_unavailable; nil: waiting won't mend it
    case off(ChartsOff, until: Date)         // 500 not_configured, 404 (a Worker without charts), 403 attest_required, 426
    case refused(ChartsAPI.ErrorCode?)       // 400, 405, 413, 422: a bug, never retried as it stands
    case noWord                              // 500 server_error, not JSON, a 2xx that isn't the body, a timeout

    /// Whether the Worker counted the call against the phone (charts.js:100-104): only
    /// charts_spent, a Google failure, and an answer that may have come after counting.
    public var counted: Bool {
        switch self {
        case .held(_, .spent), .unavailable, .noWord: true
        default: false
        }
    }
    /// When the survey (or the routes) may ask again. `unit` in [0,1) spreads phones' return.
    public func retry(at now: Date, unit: Double) -> ChartsRetry
}

public enum ChartsRetry: Hashable, Sendable {
    case hold(until: Date)            // SurveyBudget.hold(until:)
    case backOff(notBefore: Date?)    // SurveyBudget.failed(at:), but never before notBefore
}

public enum ChartsReply: Hashable, Sendable {
    case ok, renewToken, register
    case resign(serverOffset: Int?)
    case failed(ChartsFailure)

    public static func classify(status: Int, body: Data, retryAfter header: String?, now: Date) -> ChartsReply
    public static func read<T: Decodable>(_ t: T.Type, status: Int, body: Data, retryAfter: String?, now: Date) -> (reply: ChartsReply, value: T?)
}
```

`classify`, exactly. `wait` is the body's `retryAfter`, else the header, as at HarbourAPI.swift:489.

| Status and code | Reply |
|---|---|
| 200–299 | `.ok` |
| 401 with a JSON error | `.renewToken` |
| 403 `install_unknown` | `.register` |
| 403 `proof_invalid` | `.resign(serverTime − now)` |
| 403 `attest_required` | `.failed(.off(.attestRequired, now+offPause))` |
| 404 with JSON | `.failed(.off(.notConfigured, now+offPause))` (a Worker deployed without charts routes) |
| 400, 403 (other), 405, 413, 422 with JSON | `.failed(.refused(code))` |
| 426 with JSON | `.failed(.off(.upgrade, now+offPause))` |
| 429 with JSON | `.failed(.held(now+max(1, wait ?? 60), .phoneLimit))` |
| 500 `not_configured` | `.failed(.off(.notConfigured, now+offPause))` |
| 500 other | `.failed(.noWord)` |
| 502 `charts_unavailable` | `.failed(.unavailable(wait.map { now+$0 }))` |
| 503 `charts_spent` | `.failed(.held(now+(wait ?? spentFallback), .spent))` |
| 503 `harbour_closed` | `.failed(.held(wait.map { now+$0 } ?? nextUTCMidnight, .closed))` |
| Not JSON, and `HarbourReply.isDailyLimitPage(body)` (internal, HarbourAPI.swift:541) | `.failed(.held(min(nextUTCMidnight, now+3600), .closed))` |
| Anything else | `.failed(.noWord)` |

`retry(at:unit:)`:
- `.held(u, .phoneLimit)` gives `.hold(u + limitSpread·unit)`.
- Other `.held(u, _)` gives `.hold(u + closedSpread·unit)`.
- `.off(_, u)` and `.notOpen` give `.hold(u)`. For `.notOpen`, `u` is `now + offPause`.
- `.unavailable(r)` gives `.backOff(r.map { $0 + limitSpread·unit })`.
- `.offline`, `.noWord` and `.refused` give `.backOff(nil)`.
- It uses `HarbourSchedule.clampUnit` (HarbourSchedule.swift:194).

**The meter** (same file). It mirrors `countPhone` (charts.js:105-124) so the phone never sends a call the Worker would refuse. It counts in the server's clock.

```swift
public struct ChartsMeter: Hashable, Sendable {
    private var night = Int.min, minute = Int.min, inMinute = 0, inNight = 0
    private var heldUntil: Date?
    public init() {}
    static func night(of t: Int) -> Int    // floor((t − 12·3600) / 86400), as saltDay
    /// Counts one call at `now` and returns nil, or returns when one may go (counting nothing):
    /// the next UTC minute's start, or 12:00 UTC when the night's 120 are spent.
    public mutating func take(at now: Date) -> Date?
    /// A call the Worker didn't count (refused before counting, a 401, never sent).
    public mutating func giveBack(takenAt: Date)
    /// The Worker said rate_limited: nothing before then, whatever the count says.
    public mutating func hold(until: Date)
}
```

It is kept in memory only (Claude's default). After a relaunch the phone may meet one 429. That costs nothing: the Worker writes nothing for it (charts.js:120-123).

#### 2. Core: small changes to existing files

- **`Chart.swift`**, after `throttled(at:)` (Chart.swift:761-765): `public mutating func hold(until date: Date) { if let blockedUntil, blockedUntil >= date { return }; blockedUntil = date }`. The wait is the source's, so the back-off isn't doubled, and an earlier hold never shortens a later one. `nextChance` already honours `blockedUntil` (Chart.swift:744), so the survey's single wake-up (AppModel.swift:1211-1214) works unchanged.
- **`Passage.swift`**: the same `hold(until:)` on `RouteBudget`, beside `throttled(at:)` (Passage.swift:277-280), for times.
- **`Pub.swift`**:
  - Add `public static let googlePrefix = "google:"`.
  - Add `public struct Attribution: Codable, Hashable, Sendable { var provider: String; var url: URL? }`.
  - Add two optional fields, `public var mapsURL: URL?` and `public var attributions: [Attribution]?`, as init parameters defaulting to nil. Every existing call site still compiles, and old JSON decodes, because synthesized Decodable uses `decodeIfPresent` for optionals.
  - Add `static func httpsURL(_:) -> URL?`, which accepts https only.
  - The literal `"google:"` stays where it is (GooglePlaces.swift:89, Pub.swift:12, Rendezvous.swift:101-102). Switching those lines to the constant is optional and changes nothing.
  - Google documents `places.attributions` as data providers that must be shown with the result. That reading is to be checked against the policies page. Where the plate shows them belongs to the plate's design; this only carries them.

#### 3. App: `Binnacle/Charts/` (new synchronized subfolder, like `Binnacle/Harbour/`)

##### `ChartsClient.swift`

The wire, stateless. It deliberately repeats the ~40 lines of HarbourClient's `send` instead of sharing them, so the harbour stays byte-for-byte as it is. It also gets its own URLSession, so harbour and charts calls never share a connection (Claude's default).

```swift
import Foundation
import OSLog
import BinnacleCore

/// The phone's side of the charts calls (docs/harbour-api.md, "Charts"). Never carries
/// the harbour's token or key; logs an error code at most, never a token, square or origin.
final class ChartsClient: Sendable {
    struct Answer<T: Sendable>: Sendable { var reply: ChartsReply; var value: T? }
    private let session: URLSession            // configured as HarbourClient.swift:32-40, a separate instance
    private let clientValue: String            // HarbourAPI.clientValue(...), as HarbourClient.swift:41-43
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "charts")

    @concurrent func install(_ b: HarbourAPI.InstallRequest) async -> Answer<HarbourAPI.InstallResponse>   // HarbourAPI.Path.install
    @concurrent func token(_ b: ChartsAPI.TokenRequest) async -> Answer<ChartsAPI.TokenResponse>           // ChartsAPI.Path.token, no Authorization
    @concurrent func sound(_ b: ChartsAPI.SoundRequest, token: String) async -> Answer<ChartsAPI.SoundResponse>
    @concurrent func times(_ b: ChartsAPI.TimesRequest, token: String) async -> Answer<ChartsAPI.TimesResponse>
    @concurrent func leave(_ b: HarbourAPI.LeaveRequest) async -> ChartsReply                              // never a token

    private func send<B: Encodable & Sendable>(_ path: String, body: B, token: String?) async -> (ChartsReply, Int, Data, String?, Date) {
        guard HarbourEndpoint.isOpen else { return (.failed(.notOpen), 0, Data(), nil, Date()) }   // HarbourEndpoint.swift:19
        // POST HarbourEndpoint.url(path); Binnacle-Client, Accept, Content-Type; "Bearer " + token if any
        // do { data, response → ChartsReply.classify(...) ; log code only on .failed(.refused/.off) }
        // catch { PubSource.neverReached(error) ? .failed(.offline) : .failed(.noWord) }   // PubProviders.swift:71-80
    }
}
```

##### `ChartsVault.swift`

```swift
/// The charts' Keychain items, this device only (Keychain.setData, Support.swift:290-301),
/// apart from the harbour's (HarbourVault.Item, HarbourVault.swift:23-32): joining or leaving
/// the harbour never touches them, and nothing here touches the harbour's.
enum ChartsVault {
    enum Item { static let key = "charts.key"; static let token = "charts.token" }
    private static let keychain = DispatchQueue(label: "binnacle.charts.keychain", qos: .userInitiated)   // as HarbourVault.swift:129
    struct Saved: Sendable { var key: ChartsKeyRecord?; var token: ChartsTokenRecord?; var leftover: Bool }
    /// `leftover`: a key with no DefaultsKey.chartsKeyMade, so it survived an earlier install
    /// (Keychain items outlive a deleted app; defaults don't).
    static func load() async -> Saved
    static func save(key: ChartsKeyRecord?)     // queued; sets or clears DefaultsKey.chartsKeyMade
    static func save(token: ChartsTokenRecord?)
    static func wipe()
}

struct ChartsKeyRecord: Codable, Sendable { var key: ChartsKey; var installId: String? }
enum ChartsKey: Codable, Sendable, HarbourProver {   // HarbourKeys.swift:11-14
    case install(InstallKey)                         // HarbourKeys.swift:28; made by its own InstallKey.make(), never the harbour's
    // case attest(keyId: String)                    // App Attest, once the Team ID exists
    func proof(for message: [UInt8]) async throws -> HarbourAPI.Proof
    func publicKey() async throws -> String
}
struct ChartsTokenRecord: Codable, Sendable { var token: String; var expiresAt: Date }
```

`Support.swift` gets one new key: `DefaultsKey.chartsKeyMade = "charts.keyMade"`.

##### `ChartRoom.swift`

One actor per process. It holds the key, the token, the meter and the standing hold.

```swift
actor ChartRoom {
    static let shared = ChartRoom()
    private let client = ChartsClient()
    private var loaded = false
    private var key: ChartsKeyRecord?
    private var token: ChartsTokenRecord?
    private var minting: Task<Result<String, ChartsFailure>, Never>?     // one mint at a time (as HarbourModel.swift:1573-1577)
    private var meter = ChartsMeter()
    private var standing: (until: Date, failure: ChartsFailure)?        // spent, closed, off, unavailable: nothing is sent before then
    private var serverOffset = 0                                         // memory only, from a refused signed time
    private var lastAccepted = 0                                         // the last signed time the Worker took
    private var serverNow: Date { Date().addingTimeInterval(TimeInterval(serverOffset)) }

    func sound(_ s: ChartsAPI.Square, openNow: Bool) async -> Result<ChartsAPI.SoundResponse, ChartsFailure>
    func times(from fix: Coordinate, to pub: Pub, modes: [ChartsAPI.Mode]) async -> Result<ChartsTimes, ChartsFailure>
        // ChartsTimes { origin: Coordinate (the snapped one); legs: [Mode: Leg] }: routes record
        // RouteSample(origin: snapped, straightLine: from snapped) so figures(straightLine:) keeps the ratio
    func waiveOffPause()   // a survey asked for by hand clears an .off hold, never the Worker's own retry times
    func forget() async    // POST /v1/leave signed over HarbourAPI.leaveMessage with the charts key, no token; then wipe
}
```

`call(_:)`, the common path:
1. `guard HarbourEndpoint.isOpen` → `.notOpen`.
2. `loadOnce()`. A `leftover` key gets one best-effort leave and is wiped. This is Claude's default, so that deleting the app also forgets the phone's charts key on the server.
3. A live `standing` hold returns `.held(until, .standing)`, or the same `.off(...)`, without sending. Neither is counted.
4. `validToken()`.
5. `meter.take(at: serverNow)`. A refusal returns `.held(when, .phoneLimit)` without sending.
6. Send.
7. Read the reply:
   - `.ok` with a value → success.
   - `.renewToken` the first time → `meter.giveBack`, drop the token, go back to step 4 once. A 401 is refused before counting (charts.js:56-59, 155).
   - `.failed(f)` → `if !f.counted { meter.giveBack }`, and `meter.hold` on `.phoneLimit`. If `f` is spent, closed, off or unavailable with a time, it becomes `standing`. Return `f`.

`validToken()`:
- A saved token is used while `!ChartsAPI.needsToken(expiresAt:now: serverNow)`.
- Otherwise it awaits `minting`, or starts `mint()`.
- A phone clock that runs behind can send an expired token. That meets one 401, then one mint and one retry.

`mint()` follows `HarbourModel.newToken`'s rules (HarbourModel.swift:1588-1630):
1. `ensureKey()`: `InstallKey.makeOffMain()` (HarbourKeys.swift:69) on first need, saved. Then `POST /v1/install` with its public key, and the `installId` saved.
2. `time = max(HarbourAPI.signedTime(now: Date(), serverOffset: serverOffset), lastAccepted + 1)`. The Worker takes only a time later than the last one it accepted (keys.js:179). A refused time isn't claimed, so it isn't tracked.
3. `proof = key.proof(for: ChartsAPI.tokenMessage(installId:time:))`.
4. Read the reply:
   - `.ok` with `isChartsToken` → save `ChartsTokenRecord`, set `lastAccepted = time`.
   - `.register`, once → clear `installId` and register again.
   - `.resign(offset)`, once → adopt the offset and sign again.
   - `.failed(f)` → return `f`. A 429 here means the key's 3 tokens today are spent, so it is held to 00:00 UTC.

**Exact signed bytes.** For `installId = Base64URL.encode(0..<32) = "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8"` and `time = 1797015600`, the message is 73 bytes:
```
62696e6e61636c65206368617274732076310041414543417751464267634943516f4c4441304f4478415245684d554652595847426b61477877644868380031373937303135363030
```
Its SHA-256, the App Attest client data hash later, is `f59b878c42ec6140c22ea4aaed573a577aea045b13997a76cc44cc13b25cd4a6` (computed with Node).

**App Attest later, behind the same seam.**
- `DCAppAttestService.generateKey()` makes a second key, apart from the harbour's.
- `POST /v1/challenge`, then `attestKey(keyId, clientDataHash: SHA256(challenge bytes))`.
- `POST /v1/attest`. Apple's keyId is standard base64, so it is converted to base64url of its 32 bytes, as keys.js:66-69 expects.
- Token requests carry `assertion = generateAssertion(keyId, clientDataHash: SHA256(tokenMessage))`.
- A phone that still holds a charts install key makes the attest key, then sends a best-effort leave signed with the old one.
- This needs a `DeviceCheck` stand-in in `tools/typecheck/stubs/`.
- Until then, the deployed default answers `attest_required` to every install key (charts.js:29-37), so testing needs `CHARTS_INSTALL_KEYS="true"`.

**Widgets later.** The app can't share the token until the extension has an App Group or keychain access group, which needs the Team ID (CLAUDE.md layout). Then `ChartsVault`'s token item gains a `kSecAttrAccessGroup`, and the Worker needs the widgets' own limit, which isn't built (harbour-api.md:368).

#### 4. App: wiring into today's sources (`Binnacle/Model/PubProviders.swift`)

```swift
enum PubSourceError: LocalizedError {
    case badRequest, keyRejected, throttled, server(Int)   // unchanged (PubProviders.swift:27-32)
    /// Google through the Worker (charts only): what it said, already read.
    case charts(ChartsFailure)
    // errorDescription: unchanged for the four; for .charts, Claude's default words:
    //  .held(_, .spent) → "Google's charts are spent for now. The pubs in hand still stand."
    //  .off(.upgrade, _) → "Update Binnacle to use the charts."
    //  .off, .notOpen → "The charts aren't open yet."
    //  .refused → the .badRequest line; .offline → "No signal. The compass will try again."
    //  everything else → "The charts are out of reach. Trying again shortly."
}

enum PubSource {
    static func provider(demo: Bool) -> any PubProvider {
        if demo { return DemoPubProvider() }                                    // unchanged, first
        if let key = googleKey { return GooglePlacesProvider(apiKey: key) }    // unchanged: a pasted dev key wins
        if usesCharts { return WorkerChartsProvider(room: .shared) }
        return AppleMapsProvider()
    }
    /// Google through the Worker: Google Places chosen in Settings, and only once the
    /// harbour's address is real. Always false today (HarbourEndpoint.swift:13-19).
    static var usesCharts: Bool { HarbourEndpoint.isOpen && Preferences.placesSource == .googlePlaces }
    /// Also true for the Worker, so FigureSource never routes a Google pub by Apple
    /// (Passage.swift:199-202; AppModel.swift:1454-1462).
    static var usesGoogle: Bool { googleKey != nil || usesCharts }
}

/// The survey half owns the area-to-square mapping and the traits; this is the seam.
struct WorkerChartsProvider: PubProvider {
    let room: ChartRoom
    var traits: SourceTraits { .googleCharts }   // the survey half's (fixed tiles, cap 20, one request a sounding)
    func sound(_ area: SoundingArea) async throws -> Sounding {
        guard let square = area.square else { throw PubSourceError.badRequest }   // the survey half adds the tile
        switch await room.sound(square, openNow: area.openNow) {
        case .success(let a): return Sounding(pubs: a.pubs, counts: [a.returned], requests: 1)
        case .failure(let f): throw PubSourceError.charts(f)
        }
    }
}
```

**Why this keeps today exactly as it is**
- Demo and the pasted development key are checked first, and their code is unchanged.
- `usesCharts` is false while the endpoint is the placeholder, so `provider` and `usesGoogle` return what they return today.
- `ChartsClient` refuses to send anything even if reached.

**Full answers.** `returned` against a cap of 20 is how the survey judges a full answer, as the server's doc says (harbour-api.md:338). `more` is kept on the wire and tested, but isn't needed: Google gives a next page only behind a full page.

**Settings follow-up, inert today.** `chosenCharts` (SettingsView.swift:217-218) reads "apple" for Google without a key. Once `usesCharts` can be true, it should read `"google:worker"`, so that choosing Google triggers `sourceChanged()`.

**Survey errors** (`AppModel.soundingFailed`, AppModel.swift:1196-1246). One branch is added. Apple and the development path never throw `.charts`, so their paths run exactly as before.

```swift
let charts: ChartsFailure? = if case PubSourceError.charts(let f) = error { f } else { nil }
if let charts {
    if !charts.counted { surveyBudget.refund(1) }
} else if chart.traits != .googlePlaces || PubSource.neverReached(error) {    // unchanged (1207-1209)
    surveyBudget.refund(1)
}
if let charts {
    switch charts.retry(at: now, unit: Double.random(in: 0..<1)) {
    case .hold(let until):
        surveyBudget.hold(until: until)           // soundNext's nextChance sets the one wake-up
        guard isActive else { return }
        soundNext()
    case .backOff(let notBefore):
        guard isActive else { return }
        let retry = max(surveyBudget.failed(at: now), notBefore ?? now)
        retryAfter = retry; surveyHeld = true; wake(at: retry)
    }
} else if case PubSourceError.throttled = error { /* unchanged 1210-1215 */ } else { /* unchanged 1216-1225 */ }
// The rest (line owed, chart.soundings == 0 text, keyRefused) is unchanged; describe() covers .charts.
```

A survey asked for by hand already calls `waiveRetry`. It also calls `await ChartRoom.shared.waiveOffPause()`.

**Times (the routes half owns `FigureSource`).** Map each times outcome like this:

| Outcome | What the routes do |
|---|---|
| `.route` | `RouteBook.record` (Passage.swift:140), taken from the snapped origin |
| `.noRoute` | `markUnroutable` (Passage.swift:152) |
| `.unavailable(nil)` | Most likely an unknown place: `markUnroutable` (Claude's default) |
| `.held`, `.off`, `.unavailable(at)` | `routeBudget.hold(until:)` |
| `.offline`, `.noWord` | End the round on estimates, as the Apple branch does (AppModel.swift:1653-1656) |

Ask only the passage in use (`ChartsAPI.Mode(passage)`), Claude's default: each mode is one billed route (charts.js:174).

#### 5. With no Worker, or with a Worker missing its parts

| Situation | What happens |
|---|---|
| Placeholder endpoint (today) | The Worker provider is never chosen. `ChartsClient` sends nothing and answers `.notOpen`. No key is made and nothing is registered. |
| Worker without charts routes | 404 → `.off(.notConfigured)`, paused 1 hour |
| Worker without `GOOGLE_PLACES_KEY` or `TOKEN_KEY` | 500 `not_configured` on the token call itself, before anything is claimed (charts.js:24-27, 48) → paused 1 hour, no token wasted |
| `CHARTS_INSTALL_KEYS` unset | 403 `attest_required`, nothing claimed (keys.js:118) → paused 1 hour |
| Owner's `CLOSED` switch | The charts keep working (worker.js:36) |
| Build below `MIN_CLIENT` | `.off(.upgrade)` |

#### 6. What stays unchanged

These are untouched:
- HarbourAPI, HarbourReply, HarbourClient, HarbourVault, HarbourModel and HarbourKeys. InstallKey is only reused.
- wire.json and HarbourWireTests.
- AppleMapsProvider, GooglePlacesProvider and GooglePlaces.swift.
- DemoPubProvider and Demo.
- The server.

Edited:
- Pub.swift: two optional fields and a constant.
- Chart.swift and Passage.swift: one `hold(until:)` each.
- PubProviders.swift: one enum case, the provider order and `usesGoogle`.
- AppModel.soundingFailed: one branch.
- Support.swift: one DefaultsKey.

Docs to update when built: harbour-api.md:62's "The charts client isn't written yet", google.md:3, and the plan's "Where things stand".


### Tests to add

- Core, BinnacleCore/Tests/BinnacleCoreTests/ChartsWireTests.swift: reads server/tests/fixtures/charts.json the way HarbourWireTests reads wire.json (#filePath, HarbourJSONValue). testTheFixtureIsForThisEvening checks that charts.now == wire.now == 1797015600.
- ChartsWireTests.testThePhonesChartsBodiesAreTheOnesTheWorkerTakes: (1) SoundRequest(square: Square(z:15,x:16095,y:10207)!, openNow: true) encodes to requests.sound. (2) TimesRequest(from: Coordinate(55.97532, -3.17196), to: a Pub with id "google:ChIJ_test_anchor_and_lantern", modes: [.drive, .walk]) encodes to requests.times: snapped, walk before drive. (3) ChartsAPI.TokenRequest(installId:time:proof: .signature("c2ln")) encodes to wire.json requests.token, as charts.json's about says.
- ChartsWireTests.testTheChartsTokenIsSignedOverItsOwnLabel: tokenMessage(installId: Base64URL.encode(0..<32), time: 1797015600) is exactly the 73 bytes 62696e6e61636c65206368617274732076310041414543417751464267634943516f4c4441304f4478415245684d554652595847426b61477877644868380031373937303135363030. It differs from HarbourAPI.tokenMessage and leaveMessage for the same ID and time. Note the SHA-256 f59b878c… for the App Attest work.
- ChartsWireTests.testThePhoneKnowsEveryChartsError: Set(ChartsAPI.ErrorCode.allCases.map(\.rawValue)) == Set(charts.json errorCodes). HarbourAPI.ErrorCode still equals wire.json's list, and that existing test stays untouched.
- ChartsWireTests.testTheSoundAnswerReadsAsPubs: responses.sound decodes to 2 places, returned 4, more true. pubs gives ids "google:ChIJ_test_anchor_and_lantern" and "google:ChIJ_test_north_light", source .googlePlaces, closesAt 1797030000 and 1797033600 as Dates, addresses, ratings, ratingCount 812 and 64, an attribution "Example Data Co" with an https URL on the first and none on the second, and mapsURL set.
- ChartsWireTests.testTheWorkerAndTheDirectPathChartTheSamePubs: GooglePlaces.decodeAnswer(google.search from the fixture) and SoundResponse(responses.sound).pubs agree on id, name, coordinate, address, rating, ratingCount, isOpen, closesAt, opensAt and source. Returned is 4 on both paths. This proves the development key and the Worker give the logbook, badges, cards and Rendezvous the same ids.
- ChartsWireTests.testTheTimesAnswerReads: responses.times gives walk .route(164 s, 212 m) and drive .route(119, 640). {"walk": null} gives walk .noRoute. {} has no walk entry.
- ChartsWireTests.testSpentReadsAsAHoldUntilMidnightPacific: classify(503, responses.spent, now: the fixture's now) gives .failed(.held(until: Date(1797062400), .spent)), and counted is true.
- ChartsWireTests.testEveryPlaceLiesInTheSquare (optional): Square.containing for each fixture place at zoom 15 gives 15/16095/10207.
- Core, ChartsAPITests.swift, origin: snap(55.9753) == 55.975 and snap(-3.17196) == -3.172. -0.0004 gives 0, never -0. Values are clamped to ±90/±180. A non-finite fix gives nil. A sweep over a grid of coordinates, after a JSONEncoder/JSONSerialization round trip, satisfies the Worker's rule |v·1000 − round(v·1000)| ≤ 1e-6 (charts.js:78-79). This runs on Linux, and in CI's macOS core tests for Darwin's encoder.
- ChartsAPITests, bodies and squares: TimesRequest is nil for an Apple pub, empty modes or an invalid place ID, and removes repeated modes. Its keys are exactly origin, place and modes, with origin holding exactly latitude and longitude. SoundRequest's keys are exactly square and openNow. Square is nil at zoom 9 and 18 and for x ≥ 2^z, its key round-trips, and a leading zero is refused.
- ChartsAPITests, lenient reading: a sound answer with one place lacking a name and one with a bad id drops just those and keeps returned. A googleMapsUri or providerUri that isn't https gives a nil URL.
- ChartsAPITests, tokens: isChartsToken accepts a c1. token, and refuses a v1. harbour token, a short MAC and an empty payload. needsToken is true for nil and for 119 s left, false for 121 s left. In the noon example, a token minted at 23:00 UTC that ends at 12:00 does not need renewing at 11:00.
- ChartsAPITests.classify table: 200 is .ok. 401 with JSON is .renewToken, without JSON .noWord. 403 install_unknown is .register. 403 proof_invalid with serverTime is .resign(offset). 403 attest_required, 404 with JSON, 426 and 500 not_configured are .off with now+3600. 400, 413 and 422 are .refused(code). 429 is .held(.phoneLimit), from the body's retryAfter or else the header. 502 with retryAfter 30 is .unavailable(now+30), without it .unavailable(nil). 503 harbour_closed is .held(.closed). A Cloudflare 1027 page is held until min(00:00 UTC, +1 h). A 200 captive-portal HTML page through read() is .failed(.noWord).
- ChartsAPITests, counting and retries: counted is true only for .held(.spent), .unavailable and .noWord. retry(at:unit:) at unit 0 and unit 0.999: .held(.phoneLimit) adds at most 5 s, spent and closed add at most 300 s, .off holds to its own time, .offline, .noWord and .refused back off with no floor, and .unavailable(at) backs off no earlier than at.
- ChartsAPITests.ChartsMeter: mirrors charts-limits.test.js:122-137 (5 calls, 15 s later 5 more, then the 11th is held to the next minute's start, 45 s) and :139-161 (120 calls in a night, then held to 12:00 UTC, and a new night resets the count). Also: giveBack frees one in the same minute, and hold(until:) refuses everything until then.
- ChartTests addition: SurveyBudget.hold(until:). take is false before the time and true after. nextChance returns the hold time. A later hold extends it and an earlier one doesn't shorten it. After a hold, throttled(at:) still waits 60 s first (the back-off isn't doubled).
- PassageTests addition: RouteBudget.hold(until:) gives take == 0 until the time, then the normal allowance.
- Pub back-compatibility: JSON for a Pub from before the change (no mapsURL or attributions) decodes, with both nil.
- App: scripts/check.sh's type-check covers Binnacle/Charts/*.swift against the existing stand-ins (Foundation, OSLog, CryptoKit and Security through InstallKey and Keychain). DeviceCheck needs a stand-in only when App Attest is built.
- End to end, once the owner deploys, on a staging Worker with CHARTS_INSTALL_KEYS="true" and a capped development Google project: the Simulator registers a second key, mints a c1 token, sounds a tile and asks times; the harbour's tables never name the charts ID. The server-side half already exists in charts-limits.test.js:31-57.

### Risks

- The deployed default refuses install keys a charts token (charts.js:29-37). Until App Attest is in the app, the charts work only with CHARTS_INSTALL_KEYS="true". That opens the soft cap to scripts that mint fresh keys, which is the server's documented reason for the default.
- The harbour and charts calls share the phone's IP and timing at Cloudflare's edge. The Worker stores neither, and Workers logs are off. Separate keys, separate URLSessions and separate Keychain items keep everything the app and the server hold apart, but anyone watching traffic at the edge could still correlate the two.
- The meter is kept in memory. After a relaunch, or with a phone clock off by tens of seconds, the phone can meet a 429. That costs nothing (the Worker writes nothing for it), and the answer's retryAfter is obeyed.
- Each key has 3 tokens a UTC day. Guards against wasting them: the 120 s margin, one mint at a time, one retry on 401, and signed times kept later than the last accepted. A phone that loses its Keychain token repeatedly could still spend all 3 and be held until 00:00 UTC.
- JSON number formatting differs by platform. If Darwin's encoder writes 17 significant digits (55.975000000000001), the Worker still parses the same double, so its check passes; its tests accept 55.97500000000001. CI's macOS core run is the proof on Darwin.
- Adding fields to Pub changes its Hashable and Codable shape. Old JSON decodes, but anything comparing Pubs now also compares the attributions and the Maps URL.
- Every sound and times call sends a position (a tile down to about 170 m, or an origin to about 60–110 m). Consent to sending the position to Google through Binnacle's server has to be in place before usesCharts can be true (docs/google.md, section 3). The consent screen isn't part of this design, so whatever gates usesCharts must include it.
- A pasted development key still wins over the Worker, by design, to keep that path unchanged. Someone testing the Worker on a development build has to clear the pasted key first.
- A not_configured from Google refusing the key arrives after the Worker counted the call (google.js:156). The phone treats every .off as not counted, so its own budget can be a little more generous than the server's. The server's 429 corrects it.
- The leave for a leftover key, and forget(), are best effort. Without signal, the server keeps the key until its 180-day sweep (sweep.js:47; rules.js:47).

### Open questions

- Once the endpoint is real, does Google through the Worker become the default source (today Preferences registers Apple Maps, Support.swift:57)? And does Apple come off the plate in release builds, Claude's lean (a) in docs/google.md section 4?
- When should the charts key be forgotten (a leave signed with it)? Never automatically (the server sweeps it after 180 days unused), when the user picks Apple Maps in Settings, or from a Settings row? Claude's default is none of these yet, apart from a key left over from an earlier install.
- Should the meter persist across launches (counts only, in UserDefaults), to avoid the odd 429 after a relaunch? Claude's default is memory only.
- Times: ask only the passage in use (Claude's default, one billed route), or walk and drive together when the board shows both?
- When the charts are off (not_configured, attest_required), should the survey fall back to Apple? That is option (b) in docs/google.md section 4. Claude's lean is no: the plate says the charts are out of reach.
- Should there be a DEBUG-only staging host, such as the Worker's free workers.dev address, so the client can be tested before the domain is bought? Claude's default is none until the owner asks.
- Should charts.json gain a "rules" block (perMinute, perNight, minZoom, maxZoom, originStep, nightTurnsUTCHour), checked by both suites, so the phone's mirrored limits can't drift from server/src/rules.js? That would be a small change to the fixture and the server tests.
- Where does the plate show Google's per-place attributions, and does Rendezvous use googleMapsUri instead of building its own query_place_id URL? Should the selection use types to drop non-pubs, given strictTypeFiltering is false?
- Claude's defaults to confirm or change: the 120 s token margin, the 1-hour pause after not_configured, attest_required or upgrade, the fallback when charts_spent comes without retryAfter, and the jitter (0–5 s after rate_limited, 0–300 s after spent or closed).

## The app's integration

### In short

This is a design for the app's side of Google through Binnacle's Worker. Nothing was edited. The new `WorkerChartsProvider` sounds Web Mercator tiles through `POST /v1/charts/sound`, using a charts key and token of its own that nothing links to the harbour's. Settings offers it as a third choice, "Google Maps". The choice only appears when `HarbourEndpoint.isOpen` (or under `-demo -charts`), and taking it asks for consent first. With the endpoint still a placeholder, Settings and the app behave exactly as they do today. Times for the needle's own pub come from `/v1/charts/times`: the fix is snapped to 0.001° inside the request type, the request goes out after the pick, and it draws on the same per-phone minute and night allowance as the soundings, because the server counts both together. The Worker's refusals are classified in the core (charts_spent, rate_limited, not_configured, charts_unavailable, attest_required, upgrade). Each sets a hold for exactly the server's retryAfter, refunds the request only when the server didn't count it, and says one of the new SurveyText lines. Google content gets a 30-minute life, which applies to the Worker source only (Claude's default). Its chart is surveyed again at 25 minutes. Carried pubs lapse at 30 minutes, and then the plate shows "Charts out of reach" (google.md 4(a)). The plate gains a Google Maps credit row; it isn't there today on either Google path. A `-charts` launch option swaps in a stub transport, so CI exercises the client's encoding, reply handling and decoding without a network. Apple Maps and the plain demo behave exactly as today. The dev pasted-key path is unchanged except in two places, each stated with its reason: the plate credit, and reverse-geocoding the phone's fix instead of Google's coordinate. Widgets' tokens, App Attest, making Google the default, Apple off the plate, and the logbook, badge and harbour changes are left for later.

### The design

Design only, no file edited. Claude's choices are marked "default (Claude's)"; the owner can change any of them.

#### 0. Dependencies on the other parts of this round
This design uses three things that other parts may write. If they land differently, only the seams named here move.
- **The fixed grid.** A `SourceTraits` flag (say `grid: .mercator`) and `SoundingArea.square: String?` ("z/x/y") set for that grid. Also a tile-bounds helper, used only by the demo stub. Today `SoundingArea` has only tile, centre, radius and side (Chart.swift:212-219), laid out around the chart's origin (Chart.swift:98-112). harbour-api.md:283 says that has to change for the charts.
- **Charts wire types in the core** (`ChartsAPI`, checked against server/tests/fixtures/charts.json the way HarbourWireTests:100 checks wire.json). The minimal shape is sketched in section 3 in case nobody else writes it.
- **The token/identity client.** Sketched in section 3, because the provider can't work without it.

#### 1. What the app does today (read from the code)
- **Source choice.** `PubSource.provider` returns the demo provider, then Google with a pasted key, then Apple (PubProviders.swift:44-48). "Google chosen with no key" falls back to Apple (PubProviders.swift:50-60). Settings has two choices: `PlacesSource.allCases` in the picker (SettingsView.swift:49-59; Support.swift:45-51), and the stored default is Apple (Support.swift:58).
- **Times.** Google pubs are never routed by Apple. `FigureSource.choose` gives `.routes` only for Apple pubs while Apple is the chosen source; everything else gets `.estimates` (Passage.swift:193-202), and the existing test is PassageTests.swift:240-253. AppModel routes only with `figureSource.asksForRoutes` (AppModel.swift:1454-1462, 1621-1622), through `AppleRouteProvider` (Routes.swift:21-39; AppModel.swift:231). So on the dev path a Google pub shows straight-line estimates ("about 6 min"). There are no Google times today.
- **Budgets.** `SurveyBudget.googlePlaces` is 40 a survey, 10 a minute and 120 a night (Chart.swift:652). The minute is a rolling 60-second window (Chart.swift:664-674). The night turns at 06:00 local through `ServiceRules.nightKey` (AppModel.swift:1001-1007). Each source has its own budget, parked by `SourceTraits` (AppModel.swift:183-186, 914-930). The server counts 10 a minute in UTC minutes and 120 a night until 12:00 UTC, with sounds and times together (harbour-api.md:366; server/src/rules.js:54-55).
- **Failures.** A Google failure is refunded only if it never reached Google (AppModel.swift:1207-1209). A throttle backs off from 60 s, doubling to 600 s (Chart.swift:761-765). Other failures retry after 30 s, doubling to 300 s (Chart.swift:775-781). With nothing on the plate, the plate reads "Charts out of reach" (CompassScreen.swift:1055) over `PubSource.describe` (CompassScreen.swift:1187; AppModel.swift:1230-1231). A refused key is said at every attempt (AppModel.swift:1229, 1242-1244).
- **Content life.** A chart lives 4 hours (`Survey.maxAge`, Chart.swift:48; ChartPolicy, Chart.swift:576). If a new chart can't sound, the last survey stays in use until 06:00 (plan.md:41).
- **Attribution.** The plate has no Google credit on the dev path or any other. Only the share cards use the logo (`CardCredit`, CardSheet.swift:392-416, asset `Cards/GoogleMapsLogoWhite`), and README.md:179 says "The plate shows neither".
- **Apple handling Google content.** The dev path reverse-geocodes the Google pub's own coordinate at logging, through `PlaceLookup` / CLGeocoder (AppModel.swift:740; PubProviders.swift:225-235). google.md:70 reads that as barred by ToS 3.2.3(a).
- **The demo.** Demo pubs carry `source: .googlePlaces` (Demo.swift:42). So the credit must be keyed off the provider's traits, not `Pub.source`, or the demo's screenshots would change.

#### 2. Choosing the source
**Support.swift.** Change `PlacesSource` (Support.swift:45-51):
```swift
enum PlacesSource: String, CaseIterable, Identifiable {
    case appleMaps
    case googlePlaces      // your own key, for development; raw value unchanged, so a stored choice still reads
    case googleCharts      // Google Maps through Binnacle's server
    /// Offered only with a harbour endpoint (or the demo's stand-in Worker); otherwise Settings is as today.
    static func offered(demo: Bool) -> [PlacesSource] {
        chartsOffered(demo: demo) ? [.googleCharts, .appleMaps, .googlePlaces] : [.appleMaps, .googlePlaces]
    }
    static func chartsOffered(demo: Bool) -> Bool { HarbourEndpoint.isOpen || (demo && LaunchOptions.charts != nil) }
    var label: String {   // labels: default (Claude's)
        switch self {
        case .appleMaps: "Apple Maps"
        case .googlePlaces: Self.chartsOffered(demo: LaunchOptions.isDemo) ? "Google Places key" : "Google Places"
        case .googleCharts: "Google Maps" }
    }
}
```
- New `DefaultsKey.chartsConsent = "charts.consent"` (an Int version) and `chartsConsentAt`.
- `enum ChartsConsent { static var given: Bool; static func give(at:) }` against `ChartsRules.consentVersion = 1` in the core.
- New Keychain accounts `charts.install` and `charts.token`, stored through `Keychain.setData`, so this device only (Support.swift:290-302). They are never the harbour's items (HarbourVault.Item).
- The registered default stays `.appleMaps` (Support.swift:58).
- An older build reading "googleCharts" falls back to Apple (Support.swift:75).

**PubProviders.swift.** Change `PubSource` (PubProviders.swift:43-60):
```swift
enum PubSource {
    enum Choice: Equatable, Sendable { case appleMaps, googleKey, googleCharts }
    /// Where the search goes now. Google Maps chosen with no server, or without consent, searches Apple,
    /// just as Google chosen with no key does (lines 50-54 today).
    static func choice(demo: Bool) -> Choice {
        if demo { return LaunchOptions.charts != nil ? .googleCharts : .appleMaps }
        switch Preferences.placesSource {
        case .googleCharts where HarbourEndpoint.isOpen && ChartsConsent.given: return .googleCharts
        case .googlePlaces where googleKey != nil: return .googleKey
        default: return .appleMaps
        }
    }
    static func provider(demo: Bool) -> any PubProvider {
        if demo { return LaunchOptions.charts.map(WorkerChartsProvider.demo) ?? DemoPubProvider() }   // the plain demo is unchanged
        switch choice(demo: false) {
        case .googleCharts: return WorkerChartsProvider(service: .shared)
        case .googleKey: return googleKey.map { GooglePlacesProvider(apiKey: $0) } ?? AppleMapsProvider()
        case .appleMaps: return AppleMapsProvider()
        }
    }
    static var usesGoogle: Bool { choice(demo: false) != .appleMaps }
}
```
**AppModel.** `searchUsesGoogle` (AppModel.swift:244-247, 287, 915) becomes `searchChoice: PubSource.Choice`, read at the same three places. In init and in `takeUpSource`:
```swift
chartsTimes = (provider as? WorkerChartsProvider).map { ChartsTimesProvider(service: $0.service) }
```
`googleOnPlate` (an observed Bool) is set from the traits: `.googlePlaces` or `.charts`.

**Consent (SettingsView).** google.md:74 cites ToS 4.4(c)(iii), "express, prior, revocable consent".
- `.onChange(of: source)`: if the new choice is `.googleCharts` and consent hasn't been given, remember the old choice and raise `.confirmationDialog`.
  - Title: "Use Google Maps for the charts?"
  - Message: "Binnacle's server asks Google Maps for open pubs in the map square you're in, and for the time to the pub the needle's on from your position rounded to about 100 metres. Google sees the server, never your phone. Nothing is kept. You can switch back here at any time."
  - Buttons: "Use Google Maps" calls `ChartsConsent.give`; Cancel puts the old choice back.
  - Words: default (Claude's). The final words are the owner's and a lawyer's.
- While Google Maps is chosen, the section shows two rows that open Google's terms (maps.google.com/help/terms_maps/) and privacy policy (policies.google.com/privacy), per google.md:74. They use `Button` plus `openURL`: the SwiftUI stand-ins have no `Link`.
- The picker uses `PlacesSource.offered(demo:)` (was `allCases`, SettingsView.swift:50).
- The footer is per choice. The Apple and key texts are as today (SettingsView.swift:69). Google Maps gets: "Pubs, ratings, hours and times from Google Maps, through Binnacle's server, which keeps no position, square or pub."
- `chosenCharts` (SettingsView.swift:217-219) gains `"charts"` for `.googleCharts` when offered and consented. So closing Settings calls `sourceChanged` exactly as it does for the other sources (SettingsView.swift:142-144; AppModel.swift:677-695).
- Under `-demo -charts`, the picker shows Google Maps through a constant binding, so nothing is saved.
- Switching away just stops calls and sends no leave. A new key per switch would also mint a new server-side night ID. Default (Claude's).

#### 3. The charts service (app) and its wire types (core)
**New app folder `Binnacle/Charts/`.** It joins the target by itself (synchronized folders).

**ChartsTransport.swift**
```swift
protocol ChartsTransport: Sendable { func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) }
/// Its own ephemeral session, as HarbourClient's (HarbourClient.swift:26-44); never shared with the harbour.
/// With the placeholder endpoint nothing leaves the phone: URLError(.cannotFindHost), which
/// PubSource.neverReached counts as never sent, so it's refunded.
struct LiveChartsTransport: ChartsTransport { ... }
```
**ChartsService.swift**
```swift
/// docs/harbour-api.md, "Charts": a key and a token of the charts' own, apart from the harbour's, so no row links them.
actor ChartsService {
    static let shared = ChartsService(transport: LiveChartsTransport(), store: .keychain)
    static func demo(_ stub: ChartsStub) -> ChartsService { ChartsService(transport: DemoChartsTransport(stub), store: .memory) }
    enum Store { case keychain, memory }
    private var install: ChartsInstall?   // InstallKey (HarbourKeys.swift:28) + installId; Keychain "charts.install"
    private var token: ChartsToken?       // Keychain "charts.token"
    private var tokenTask: Task<String, Error>?
    private var serverOffset = 0          // memory only, never HarbourVault's
    func call<B: Encodable & Sendable, A: Decodable & Sendable>(_ path: String, _ body: B, as: A.Type) async throws -> A {
        var renewed = false
        while true {
            let t = try await currentToken()
            let raw = try await post(path, body, token: t)           // URLError passes through untouched
            switch ChartsReply.classify(status: raw.status, body: raw.body, retryAfter: raw.retryAfter, now: raw.at) {
            case .ok: guard let v = try? JSONDecoder().decode(A.self, from: raw.body) else { throw PubSourceError.server(raw.status) }; return v
            case .renewToken where !renewed: renewed = true; dropToken(t)
            case .failed(let f): throw PubSourceError.charts(f)
            default: throw PubSourceError.server(raw.status)
            }
        }
    }
    func prewarm() async { _ = try? await currentToken() }
    private func currentToken() async throws -> String
}
```
How `currentToken()` works:
- It renews when `ChartsTokens.needsNew(expiresAt:now:)` says so.
- `ensureInstall` registers through `POST /v1/install` with `HarbourAPI.InstallRequest`.
- It signs `ChartsAPI.tokenMessage(installId:time:)`: "binnacle charts v1", a zero byte, the install ID, a zero byte and the time (harbour-api.md:266).
- It posts to `/v1/charts/token` with `HarbourAPI.TokenRequest`.
- It registers again once on `install_unknown` and signs again once on `proof_invalid`, as HarbourModel does (HarbourModel.swift:1589-1631).
- The proof goes through `HarbourProver` (HarbourKeys.swift:11-14). That is the seam App Attest plugs into later.

What is logged: an error code at most. Never a token, square, origin or place, in line with the server's "Kept and logged: Nothing" (harbour-api.md:383).

AppModel calls `prewarm()` from `start()` when the choice is `.googleCharts`, so a first bearing doesn't pay for install, token and sound in a row. Default (Claude's).

**Core: new `BinnacleCore/Sources/BinnacleCore/ChartsAPI.swift`** (use the other part's version if it lands)
```swift
public enum ChartsAPI {
    public enum Path { public static let token = "/v1/charts/token", sound = "/v1/charts/sound", times = "/v1/charts/times" }
    public static func tokenMessage(installId: String, time: Int) -> [UInt8] { HarbourAPI.signedMessage("binnacle charts v1", installId: installId, time: time) }
    public struct SoundRequest: Codable, Hashable, Sendable { public var square: String; public var openNow: Bool }
    public struct Attribution: Codable, Hashable, Sendable { public var provider: String; public var providerUri: String? }
    public struct Place: Codable, Hashable, Sendable { id, name, latitude, longitude, address?, rating?, ratingCount?,
        isOpen?, closesAt: Int?, opensAt: Int?, type?, types?, googleMapsUri?, attributions: [Attribution]? }
    public struct SoundResponse: Codable, Hashable, Sendable {
        public var places: [Place]; public var returned: Int; public var more: Bool
        /// "google:" + id, as GooglePlaces.decodeAnswer keeps them (GooglePlaces.swift:89), times from seconds since 1970.
        public func pubs() -> [Pub]
    }
    public enum Mode: String, Codable, Sendable { case walk, drive; public init(_ p: PassageMode) }
    public struct Origin: Codable, Hashable, Sendable { public let latitude: Double, longitude: Double }
    public struct TimesRequest: Encodable, Hashable, Sendable {
        public let origin: Origin; public let place: String; public let modes: [Mode]
        /// Takes the raw fix and snaps it, so an unsnapped origin can't be built (harbour-api.md:348).
        /// Nil when `place` isn't 1–512 of A–Z a–z 0–9 _ -.
        public init?(from fix: Coordinate, place: String, modes: [Mode])
    }
    public enum Leg: Hashable, Sendable { case notAsked, noRoute, route(seconds: Double, metres: Double) }
    public struct TimesResponse: Decodable, Sendable { public let walk: Leg; public let drive: Leg }   // null → .noRoute
    public static func snap(_ c: Coordinate) -> Coordinate   // (deg × 1000).rounded() / 1000
    public enum ErrorCode: String, CaseIterable, Sendable { /* charts.json's 18 errorCodes */ }
}
```
Other core changes:
- `Pub` (Pub.swift:3-58) gains `public var attributions: [String]?`. It is optional, so old JSON still decodes.
- `Pub` gains `public var googlePlaceID: String? { id.hasPrefix("google:") ? String(id.dropFirst(7)) : nil }`.
- `ChartsTokens.needsNew(expiresAt:now:)` is true when no token is held or under 2 minutes are left. It deliberately doesn't use the harbour's "under an hour" rule (HarbourSchedule.swift:188-192). A charts token never runs past 12:00 UTC (harbour-api.md:273), so a token taken at 11:00 UTC would have under an hour from the start: renewing on every call would spend the key's 3 tokens a UTC day.

**WorkerChartsProvider.swift**
```swift
struct WorkerChartsProvider: PubProvider {
    let service: ChartsService
    var openNow = true          // default (Claude's), google.md:41
    var traits: SourceTraits { .charts }
    func sound(_ area: SoundingArea) async throws -> Sounding {
        // Only the fixed grid's square, never a centre or radius.
        guard let square = area.square else { throw PubSourceError.badRequest }
        let a = try await service.call(ChartsAPI.Path.sound, ChartsAPI.SoundRequest(square: square, openNow: openNow), as: ChartsAPI.SoundResponse.self)
        return Sounding(pubs: a.pubs(), counts: [a.returned], requests: 1, more: a.more)
    }
    static func demo(_ stub: ChartsStub) -> Self { .init(service: .demo(stub)) }
}
struct ChartsTimesProvider: Sendable {
    let service: ChartsService
    /// The route from the fix snapped to 0.001°, and that origin (the sample is scaled from it).
    func eta(from fix: Coordinate, to pub: Pub, mode: PassageMode) async throws -> (RouteResult, origin: Coordinate) {
        guard let place = pub.googlePlaceID, let req = ChartsAPI.TimesRequest(from: fix, place: place, modes: [.init(mode)]) else { throw RouteError.notFound }
        do {
            let a = try await service.call(ChartsAPI.Path.times, req, as: ChartsAPI.TimesResponse.self)
            guard case .route(let s, let m) = (mode == .foot ? a.walk : a.drive) else { throw RouteError.notFound }
            return (RouteResult(metres: m, seconds: s), Coordinate(latitude: req.origin.latitude, longitude: req.origin.longitude))
        } catch PubSourceError.charts(.unavailable) { throw RouteError.notFound }   // an unknown place: waiting won't help (harbour-api.md:379)
    }
}
```

#### 4. Survey wiring (AppModel; Apple and the dev path behave as today)
- `Sounding` (PubProviders.swift:6-19) gains `var more: Bool? = nil`. `more` is authoritative, because Google sends a page token only when there are more results.
- `soundingReturned` (AppModel.swift:1119-1122):
  ```swift
  let full = traits == .appleMaps ? observedCap.isFull(answer.counts) : (answer.more ?? answer.counts.contains { $0 >= traits.cap })
  ```
  and `record(..., at: now)` (section 8).
- `budget(for:)` (AppModel.swift:907-909) adds `.charts → .charts`.
- The refund test (AppModel.swift:1207) becomes:
  ```swift
  if !chart.traits.counted || PubSource.neverReached(error) || (error as? PubSourceError)?.uncounted == true { surveyBudget.refund(1) }
  ```
  `SourceTraits.counted` is computed as `self == .googlePlaces || self == .charts`, so Apple's and the dev path's outcomes are identical. Without this change, every charts failure would be refunded, including the 502s and 503s the server counted. The app's count would then drift below the server's, and the server would answer 429.
- The readout (AppModel.swift:1335) uses `chart.traits.counted`.
- **Core: `SourceTraits.charts`** (beside Chart.swift:198-208):
  ```swift
  /// Text Search over a Web Mercator tile through the Worker: 20 a page. Whether DISTANCE ranks from the tile's centre
  /// inside a rectangle is unknown (google.md, section 6), so it vouches for nothing past a complete answer and its query
  /// area is the square (Chart.swift:423-426). Every request counts toward the phone's limits on the server: no ring, one at a time.
  public static let charts = SourceTraits(cap: 20, nearestFirst: false, requestsPerSounding: 1, ring: 0, inFlight: 1, life: 30 * 60 /*, grid: .mercator */)
  ```
  `nearestFirst: false` is a default (Claude's). It costs extra splits in dense centres until a live test settles the ranking.

#### 5. Per-phone budgets (app vs server)
| | App today, dev path (Chart.swift:652) | Server (harbour-api.md:366) | App for the Worker (proposed) |
|---|---|---|---|
| A minute | 10, rolling 60 s | 10, UTC minutes, sounds and times together | 10, rolling 60 s, sounds and times together |
| A night | 120, until 06:00 local | 120, until 12:00 UTC, together | 120, until 06:00 local, together; honours the server's 429 to noon |
| A survey | 40 | none | 40, soundings only |

- Add `SurveyBudget.charts = SurveyBudget(perSurvey: 40, perMinute: 10, perNight: 120)`, plus four methods in the same file, because `recent` and `blockedUntil` are private (Chart.swift:634-639):
  ```swift
  public mutating func takeTime(at now: Date) -> Bool   // minute + night only, never the survey's 40; refused while held
  public mutating func refundTime()                     // the night only; the minute keeps it
  public mutating func hold(until date: Date)           // blockedUntil = max; doesn't touch throttled()'s backoff; nextChance already reads it (Chart.swift:747)
  public mutating func closeNight()                     // spentThisNight = perNight, so nightSpent and Settings' line read true
  ```
- **The minute.** A rolling 60-second window can never put more than 10 in a calendar minute, so it is stricter than the server's. A 429 is still possible if requests arrive out of order, and it's handled through retryAfter (section 6).
- **The night.** The app's night (06:00 local) and the server's (12:00 UTC) differ. A morning in the UK, or an evening east of about UTC+6, can meet the server's 120 first. The 429's retryAfter to noon then holds the charts and closes the app's night. Neither side resets the other.
- **Raising the minute.** plan.md:42 notes that 20 a minute would let a dense first bearing finish before its 6 s. On this path that needs `CHARTS.perMinute` (server/src/rules.js:54) and `SurveyBudget.charts` changed together, which a new test pins (see tests).
- **Refunds follow the server's counting.**
  - Not counted, so refunded: never reached the Worker, 400/413/422, 401, 403, 429.
  - Counted, so kept: 200, 502, 503 charts_spent. 500 not_configured is kept too: it is counted when Google refuses the key but not when the secret is missing, and the app can't tell which. So the app's count stays at or above the server's.

#### 6. Refusals and what the compass says
**Core.** New `ChartsReply.classify(status:body:retryAfter:now:)`: `.ok`, `.renewToken`, `.register`, `.resign(serverOffset:)`, `.failed(ChartsFailure)` or `.noWord`. It has its own error-code enum, because HarbourAPI.ErrorCode must stay equal to wire.json's list (HarbourWireTests:100).
```swift
public enum ChartsFailure: Hashable, Sendable {
    case spent(until: Date)        // 503 charts_spent, retryAfter > 120 (Google's daily quota or the soft cap: midnight Pacific)
    case busy(until: Date)         // 503 charts_spent ≤ 120 (Google's minute), 502 charts_unavailable with retryAfter
    case phoneMinute(until: Date)  // 429 rate_limited ≤ 60
    case phoneNight(until: Date)   // 429 rate_limited > 60 (to 12:00 UTC)
    case closed(until: Date)       // 503 harbour_closed
    case notConfigured             // 500
    case unavailable               // 502 with no retryAfter
    case notOpen                   // 403 attest_required (install keys before CHARTS_INSTALL_KEYS, or no App Attest)
    case upgrade                   // 426
    case refused(String?)          // 400/413/422, other 403s: a bug
    public var holdsUntil: Date?; public var counted: Bool
    public func line(clock: (Date) -> String) -> String
}
```
**New SurveyText lines** (SurveyText.swift; added to `all`, so the copy test covers them). Words: default (Claude's).
- `chartsSpent(until:)`: "Google's charts are spent until 08:00."
- `chartsBusy`: "The charts are busy. Trying again shortly."
- `chartsNotSetUp`: "Google's charts aren't set up yet."
- `chartsNotOpen`: "Binnacle's charts aren't open to this phone yet."
- `chartsUpdate`: "Update Binnacle to use Google's charts."
- `chartsClosed(until:)`: "Binnacle's server is closed until 08:00."

**What each one does.** The plate is the failed state: its title is "Charts out of reach" over the line below. The notice line sits above the plate.

| Server's answer | Hold | Plate with nothing charted | With pubs on the plate | Settings, Survey again |
|---|---|---|---|---|
| charts_spent (long) | until retryAfter | chartsSpent(until) | quiet; the existing "Charts out of reach. Using the 21:12 survey." once, if a due survey couldn't sound | chartsSpent(until) |
| charts_spent (short), charts_unavailable 30 | until retryAfter | chartsBusy | quiet | heldBack |
| rate_limited, minute | until retryAfter, refunded | (rare) heldBack | quiet | heldBack |
| rate_limited, night | until noon UTC, `closeNight()` | allowanceSpent (existing) | outOfReach once | nightSpent (existing) |
| not_configured | `failed()` backoff, 30 s to 300 s | chartsNotSetUp | said at every attempt, like a refused key | |
| charts_unavailable (no retry) | `failed()` backoff | the existing "The charts are out of reach. Trying again shortly." (PubProviders.swift:38) | outOfReach once | |
| attest_required / upgrade | `failed()` backoff (the token isn't claimed, harbour-api.md:266) | chartsNotOpen / chartsUpdate | said at every attempt | |
| offline | refunded, `failed()` | the existing "No signal. The compass will try again." | as today | |

**soundingFailed** (AppModel.swift:1194-1248) gains a first branch:
```swift
if case PubSourceError.charts(let f) = error, let until = f.holdsUntil {
    surveyBudget.hold(until: until)
    if case .phoneNight = f { surveyBudget.closeNight() }
    guard isActive else { return }
    soundNext()     // sets the one wake for the hold's end through nextChance (AppModel.swift:1058-1066)
} else if case PubSourceError.throttled = error { /* as today */ } else { /* as today */ }
lastFailureLine = PubSource.describe(error, clock: clockText)
```
- `keyRefused` (AppModel.swift:1229) becomes `PubSourceError.saysEachTime`: keyRejected, or charts notConfigured, notOpen or upgrade.
- `PubSource.describe` gains a `clock:` argument for the times in these lines.
- `SurveyReadout` gains `heldLine: String?`, so the Survey again row can say chartsSpent instead of the generic heldBack.

#### 7. Times through /v1/charts/times
- **Core, Passage.swift.** `FigureSource` gains `case chartsRoutes`. `choose` takes `chartsTimes: Bool = false`, so the existing calls and tests are unchanged:
  ```swift
  if isDemo { return routesOff ? .estimates : .demo }
  if chartsTimes { return pubSource == .googlePlaces && chosen == .googlePlaces ? .chartsRoutes : .estimates }
  return pubSource == .appleMaps && chosen == .appleMaps ? .routes : .estimates
  ```
  - `asksForRoutes` is true for `.routes` and `.chartsRoutes`.
  - `.chartsRoutes` figures come from the route book, with `RouteReuse.charts(mode)`.
  - The dev path stays at estimates. The demo stays at its stand-ins.
- **AppModel `figureSource`** (AppModel.swift:1454-1462):
  ```swift
  FigureSource.choose(isDemo: isDemo && searchChoice != .googleCharts, routesOff: …, pubSource: …,
                      chosen: searchChoice == .appleMaps ? .appleMaps : .googlePlaces, chartsTimes: searchChoice == .googleCharts)
  ```
- **Core: new `RouteReuse { radius; maxAge }`.**
  - `.apple(mode)` keeps PassageMode's 100 m / 5 min on foot and 400 m / 3 min by road (Passage.swift:27-30).
  - `.charts(mode)` is 250 m / 15 min on foot (google.md:48's 250 m) and 1 km / 10 min by road. Default (Claude's).
  - With `RouteBook.usableFor` at 2 (Passage.swift:133), a sample never outlives the 30-minute hold.
  - `RouteBook.sample`, `figures` and `stale` take `reuse: RouteReuse? = nil`.
- **refreshRoutesIfNeeded** (AppModel.swift:1621-1660), for `.chartsRoutes`:
  - It asks only for the needle's own pub. It asks only after the pick has resolved, and never while soundings are out or the firm disc is wanted, because the Worker counts both toward the same 10.
  - It needs `routeBudget.take(1, at:) > 0` first, for the 30 s gap and the backoff (Passage.swift:264-280), so failures can't eat the night. Then it needs `surveyBudget.takeTime(at:)`.
  - It asks for one mode, the passage's: walk on foot, drive by road. Default (Claude's); asking for both costs two Google routes but is still one call to the server.
  - `RouteSample.origin` is the snapped origin, and its `straightLine` is measured from that origin to the pub, so the detour ratio (Passage.swift:100-106) is the one Google actually routed.
  - Its catches:
    - `RouteError.notFound` (a null leg, or an unknown place) calls `markUnroutable`, as today.
    - `PubSourceError.charts(f)` calls `surveyBudget.hold`, `closeNight` for a phone night, `refundTime` if not counted, and `routeBudget.throttled`.
    - A never-reached error calls `refundTime`.
- **Picks don't wait for Google's times.** `advancePick` (AppModel.swift:1518-1526) finds no `routeTask`, because the guard above returns while a pick is pending, so the pick resolves on estimates. `resolvePick` then calls `refreshRoutesIfNeeded()` at its end, which fetches the chosen pub's time.
  - The plate then shows a Google time without "about".
  - A later fresh pick compares the target's Google time with the others' estimates. Accepted as a default (Claude's).
- **VoiceOver.** `announcePassage` (AppModel.swift:1596-1605) leaves Google's driving minutes out of the app's own spoken note: a new `PassageText.announceRoadUntimed(name)`, "By road, as a passenger. The Ship's Lantern." This follows google.md:84's reading of ToS 3.2.3(a)(iv) and (c)(vi). Walking times are still spoken. VoiceOver reading the plate's own label is left as is; google.md calls that unsettled.

#### 8. The 30-minute life (google.md:72, 113)
**Core, Chart.swift.**
- `SourceTraits.life: TimeInterval?`. Nil means today's rule, `Survey.maxAge`.
- `Survey.lifeLead = 5 * 60`.
- `Chart.foundAt: [String: Date]`, written by `record(..., at:)` when `life != nil`.
- `Chart.init(..., carrying:, foundAt:)` keeps each carried pub's own date.
- `isLapsed(_:at:)`. `candidates(from:now:)` drops lapsed pubs, so `rerank`, `need` and carrying all see only live content.
- `mutating dropLapsed(now:) -> Bool`.
- `nextLapse(after:)`.
- `agesAt`: `surveyedAt` + life − lead, or + maxAge.
- ChartPolicy (Chart.swift:576) tests `now.timeIntervalSince(surveyedAt) > age` with that age, so 4 hours is byte-for-byte unchanged for Apple and the dev path.
- Pubs found by a chart lapse no sooner than 30 minutes, and the chart is set aside at 25, so only carried pubs ever lapse. A carried pub on uncharted ground simply leaves that ground to be sounded.

**AppModel.**
- `beginChart` (AppModel.swift:983-996) passes `foundAt`.
- New `lapseContent(now:)`:
  ```swift
  if chart?.dropLapsed(now:) == true { rerank(); if bearings.isEmpty, chart?.soundings == 0, let line = lastFailureLine { search = .failed(line) } }
  ```
  It is called in `surveyIfNeeded` and in `start()` before the fix guard, so a plate left for an hour never shows lapsed names.
- `wake(at:)` clamps to `min(date, chart.agesAt, chart.nextLapse)` when `life != nil`. That's a no-op for Apple and the dev path.

The effect: offline or spent, the chart in hand stands for 30 minutes, then the plate shows "Charts out of reach" over the reason. This is google.md 4(a)'s lean, and it replaces plan.md:41's hold until 06:00 for this source only. The dev path keeps 4 hours. Making it the same is one argument (`life:` on `.googlePlaces`), and it's the owner's call: plan.md:41 says it costs about four times the requests in a central evening.

#### 9. Google Maps credit on the plate
- **Not present today** on any path (CompassScreen.swift:810-901; README.md:179).
- **Add** `struct PlateCredit: Equatable { var providers: [String] }` and `BearingPlate.credit: PlateCredit? = nil`. Nil leaves the plate exactly as it was.
- **Where.** In the body's VStack (CompassScreen.swift:879-893), after the title-and-details HStack and before the harbour row. That puts it directly under the Google lines and above Binnacle's harbour row, as the cards do (google.md:102).
- **Size.** It costs 10 pt of spacing plus 16 pt of logo. The plate's 18 pt bottom padding covers the 5 pt of clear space below.
- **Height is kept.** The row keeps its height whenever the source is Google, so throwing the needle never resizes the dial. The logo shows only when `pubShown && target != nil`. In north mode and the stand view it is hidden, because those plates show Binnacle's readings, not Google content.
- **The mark.** Google's own file, flat: never lit by LitPlate, tinted or engraved (google.md:68). The plate is lit brass, which this design reads as a busy background, so the default (Claude's) is Google's outlined logo. It comes from the same `Google_Maps_Attribution_Assets.zip` as the white logo, with its name and SHA-256 recorded as google.md:101 does for the white one. It goes in as `Binnacle/Assets.xcassets/Plate/GoogleMapsLogoOutlined.imageset`. The fallback is the words "Google Maps" in SF Pro 12 pt.
  - Contrast is to be read from CI shots under `-sky day` and `dusk`.
  - If it fails, the alternative is a small flat navy inset carrying the white logo.
- **Third-party providers.** When the pub has providers, the row becomes one line of text, "Google Maps · <provider>", in the same 16 pt row. The Places policies page says that when Google provides third-party attribution, "only including 'Google Maps' or the Google logo is not proper attribution" (read 19 December 2026; its exact required form isn't stated there).
- **Accessibility.** Label "Google Maps", identifier `plate.credit`.
- **Driven by** `model.googleOnPlate` (traits `.charts` or `.googlePlaces`), so the dev path gains the credit too: the terms ask for it and it adds no network call. The plain demo (traits `.demo`) is unchanged.

#### 10. What Apple handles on the Worker path
- No MKLocalSearch: AppleMapsProvider isn't used.
- No MKDirections: `FigureSource` is never `.routes` while Google is chosen.
- `logArrival` (AppModel.swift:740) passes the phone's own fix to `PlaceLookup` for Google pubs instead of Google's coordinate (google.md:70). This applies on both Google paths, by design. It's safe because logging needs a fresh fix within 60 m, so the country, region and town only differ within 60 m of a boundary. The demo is untouched (PubProviders.swift:226).
- "Open in Maps" already opens Google Maps by place ID (CompassScreen.swift:628-641).

#### 11. CI hook: a stub Worker on the phone
- **LaunchOptions** (Support.swift:111-181), with `-demo` only: `-charts worker|spent|night|unconfigured|unavailable|notopen`. It is added to the comment list there and to the README's "Demo mode".
- **ChartsDemo.swift** holds `enum ChartsStub` and `DemoChartsTransport: ChartsTransport`. It waits 300 ms, then routes by path:
  - Install answers `{"installId":"demo-install"}`.
  - Token answers a fixed `c1.demo.demo` lasting 14 h, or 403 attest_required for `notopen`.
  - Sound, for `worker`, answers `SoundResponse` with `Demo.pubs(now:)` inside the requested tile (the grid's bounds helper). IDs are like `demo_lantern`, since the place-ID charset has no ':'. It sends `returned` and `more: false`. The other modes answer the exact error bodies: charts.json's `spent` (`charts_spent`, 46800), 429 to the next noon UTC, 500 not_configured, and 502 charts_unavailable with 30.
  - Times answer `RouteSample.synthesised` figures in wire form, with `Demo.roadDetour` for drive.
  - Answers are built with the core's own wire types, so this exercises the app's request building, the reply classification, `call`'s token renewal, the decoding, holds, lines, the credit and the times path end to end. Fidelity of the field names to the server is pinned on Linux against charts.json.
  - Nothing is saved (`.memory` store).
  - `-charts` isn't combined with `-harbour`, whose demo matches on Apple place IDs (Demo.swift:57-63).
- **New shots** in scripts/screenshots.sh, before `*)` at :289, and in the CI shot list:
  ```
  charts) shoot "$shot" -charts worker ;;
  charts-spent) shoot "$shot" -charts spent ;;
  charts-settings) shoot "$shot" -screen settings -charts worker ;;
  ```
  The other modes are run by hand. Default (Claude's).

#### 12. Files
- **New:** `Binnacle/Charts/ChartsTransport.swift`, `ChartsService.swift`, `WorkerChartsProvider.swift`, `ChartsDemo.swift`; `BinnacleCore/Sources/BinnacleCore/ChartsAPI.swift` (wire, ChartsReply, ChartsFailure, ChartsTokens, ChartsRules, ChartsCopy); `BinnacleCore/Tests/BinnacleCoreTests/ChartsWireTests.swift`, `ChartsReplyTests.swift`.
- **Changed:**
  - Chart.swift: `SourceTraits.charts`, `life`, `counted`; `SurveyBudget.charts`, `takeTime`, `refundTime`, `hold`, `closeNight`; `foundAt` and lapse; age.
  - Passage.swift: `FigureSource.chartsRoutes`, `RouteReuse`.
  - Pub.swift: `attributions`, `googlePlaceID`.
  - SurveyText.swift; Terms.swift: `announceRoadUntimed`.
  - PubProviders.swift: `Sounding.more`, `PubSourceError.charts` / `saysEachTime` / `uncounted`, `PubSource.Choice`.
  - AppModel.swift, at the lines cited above.
  - Support.swift; SettingsView.swift; CompassScreen.swift: BearingPlate credit and call site :127-144.
  - Assets: the outlined logo.
  - scripts/screenshots.sh; README.md; docs/google.md and docs/plan.md when it lands.
- **Unchanged:** server/, AppleMapsProvider, GooglePlacesProvider, DemoPubProvider, HarbourClient, HarbourVault.

#### 13. Left for later, deliberately
- **App Attest for the charts key.** It needs the Team ID. It goes behind `HarbourProver` as `.assertion` proofs, and is registered through `/v1/challenge` and `/v1/attest` as a second key (harbour-api.md:264). Until then the server runs with `CHARTS_INSTALL_KEYS=true` for testing, and without it every phone gets chartsNotOpen.
- **Widgets' tokens.** They need a keychain access group or App Group, and the Worker's widget limit isn't built (harbour-api.md:368). Widgets show no Google names until then.
- **Google Maps as the default source, and its consent at first launch.** That brings new location-prompt words (project.pbxproj:444, 482), onboarding words (OnboardingView.swift:70), Google's two links in TermsView, and the privacy label.
- **Apple off the plate in release builds** (google.md 4(a)), the owner's call.
- **google.md section 3's other changes:** logbook names kept for good (`LogEntry`), badges evaluated on the phone's own fix, harbour counting by Google place IDs (`HarbourAPI.isPlaceID`'s 64-character limit, HarbourAPI.swift:398-404), the Rendezvous card, territories.
- **Forgetting the charts key** (`/v1/leave` signed with it).
- **Refreshing a lapsed chart in place** (only the tiles the needle needs) to cut the 30-minute cost. Model it first with an open-only source in ChartTests (google.md:136).
- **UI tests for the charts screens:** `plate.credit` present and labelled, and the failed line.


### Tests to add

- ChartsWireTests (Linux, against server/tests/fixtures/charts.json): SoundRequest and TimesRequest encode to the fixture's `requests.sound` and `requests.times` exactly. `responses.sound` decodes, and `pubs()` gives "google:"-prefixed IDs, coordinates, Dates from seconds since 1970, `isOpen`, attribution names, `returned` 4 and `more` true. `responses.times` decodes into `.route` legs, and a null leg reads as `.noRoute`. `Set(ChartsAPI.ErrorCode.allCases)` equals the fixture's `errorCodes`. `responses.spent` classifies as `.spent(until: now + 46800)`.
- ChartsReplyTests: every status and code maps to its ChartsFailure. 503 charts_spent with 46800 gives spent; with 60 gives busy. 429 with 40 gives phoneMinute; with 10000 gives phoneNight. 500 gives notConfigured. 502 with 30 gives busy; 502 without retryAfter gives unavailable. 403 attest_required gives notOpen. 426 gives upgrade. 401 gives renewToken; 403 install_unknown gives register; 403 proof_invalid gives resign with serverTime − now. A captive portal's 200 page reads as noWord. `holdsUntil` and `counted` match harbour-api.md:366 (the 429s and 400s not counted; spent, busy, unavailable and notConfigured counted).
- Snapping: `ChartsAPI.snap` over 10,000 random coordinates plus edge cases (−0.0004, 179.9996, ±90) produces values that, after a JSONEncoder → JSONSerialization round trip, pass the server's own rule `abs(v*1000 − round(v*1000)) <= 1e-6`. A `TimesRequest` built from a fine fix carries only the snapped origin. `TimesRequest` returns nil for a place ID with ':' or longer than 512 characters.
- Budget parity: a test reads server/src/rules.js, extracts `perMinute` and `perNight` from the `CHARTS` block, and asserts they equal `SurveyBudget.charts.perMinute` and `perNight`. Changing either side alone fails, as the wire tests do.
- SurveyBudget: `takeTime` shares the rolling minute and the night with `take`, but never touches `spentThisSurvey`. After 9 soundings, 1 time fits and an 11th request of either kind is refused. `hold(until:)` makes `take`, `takeTime` and `nextChance` wait until that date without lengthening `throttled()`'s backoff. `closeNight` makes `nightSpent` true. `refund` and `refundTime` give back the night but not the minute.
- Content life: with `.charts` traits a chart ages at 25 min (ChartPolicy returns `.aged` just after 25 min, not before). With `.googlePlaces` and `.appleMaps` it still ages after exactly 4 h; the existing testAChartAgesOutAfterFourHours is unchanged. A pub carried with `foundAt` T lapses at T+30 min: it is absent from `candidates`, `dropLapsed` removes it and the carried set, and `nextLapse` returns T+30 min. Pubs from a source with no life never lapse.
- FigureSource: `choose(..., chartsTimes: true)` gives `.chartsRoutes` only for Google pubs with Google chosen, and `.estimates` for Apple pubs or a nil source. The existing PassageTests.swift:240-253 assertions pass unchanged: the dev Google path is still estimates, the demo is still `.demo`, and Apple is still `.routes`. `.chartsRoutes` figures use `RouteReuse.charts`: a sample is reused within 250 m and 15 min on foot, asked for again after that, and unusable after 2× either limit (within the 30-minute hold).
- RoutePlanner and RouteSample for charts: a sample recorded from the snapped origin scales to the true fix within 1 m at 300 m from the pub. The ratio eases to 1 inside 100 m as today.
- Copy: the new SurveyText lines (chartsSpent, chartsBusy, chartsNotSetUp, chartsNotOpen, chartsUpdate, chartsClosed) are added to `SurveyText.all` and pass testSurveyCopyIsReadoutsWithNoDrivingDrinkOrStreaks. `PassageText.announceRoadUntimed` has no minutes and passes testCopyNeverSaysDriveThere. ChartsCopy's consent text names Google Maps and Binnacle's server.
- ChartsTokens.needsNew: a token expiring at 12:00 UTC, taken at 11:00 UTC, is not renewed again before 11:58. Over a simulated 24 hours of continuous use, at most 2 tokens are asked for (under the key's 3 a UTC day).
- Type-check: scripts/check.sh type-checks the new app files against the stand-ins in the Swift 6 mode. It adds `Link` to tools/typecheck/stubs/SwiftUI.swift only if Settings uses it; the design uses Button plus openURL.
- CI shots, read by eye: `charts` shows the plate with Google's credit centred at its foot, the demo's pub, and minutes without 'about' (Google times through the stub). `charts-spent` shows 'Charts out of reach' over "Google's charts are spent until …". `charts-settings` shows three choices with Google Maps selected, the two Google rows and the footer. The plain `compass`, `compass-road`, `compass-estimates`, `settings` and `harbour-*` shots are pixel-identical to the last good run: the demo is unchanged.
- Later, UI tests: launch `-demo -still -charts worker` and assert `plate.credit` exists with label 'Google Maps' and passes the audit. Launch `-charts spent` and assert the plate's failed line starts with "Google's charts are spent until".

### Risks

- The design depends on the fixed-grid part: `SoundingArea.square` and Mercator tiles for the `.charts` traits. Without it, `WorkerChartsProvider.sound` refuses every sounding with badRequest, and never sends a centre.
- Text Search's DISTANCE ranking inside a rectangle is unknown (google.md, section 6). `nearestFirst: false` keeps the chart correct but splits more tiles in dense centres, so a first bearing takes more requests against the server's 10 a minute.
- `openNow: true` may drop places Google holds no hours for. That is unverified for Text Search (New) and needs the live test. Pubs shut by the time you arrive also can't be charted, so they can't be logged.
- The 30-minute life raises requests about four times in a central evening (plan.md:41). With 120 a night shared by sounds and times, a dense evening can spend the night's allowance, and then the plate says the allowance is spent.
- The app's night turns at 06:00 local and the server's at 12:00 UTC. The server can answer 429 first in UK mornings, or mid-evening east of about UTC+6. It's handled through retryAfter and closeNight, but a user there may see the allowance line earlier than expected.
- The app's rolling minute is stricter than the server's UTC minute, but reordered arrivals or a slow request crossing a minute boundary can still bring an occasional 429. It's handled as a hold, but it costs that request's slot.
- The credit row shrinks the dial by about 26 pt on Google sources and adds a row at accessibility sizes where the plate is already at its least height. The logo's contrast on brass varies with the sky, and the outlined logo file isn't in the repo yet.
- Mixed bases: after a pick, the target has a Google time while the others have estimates, so a later fresh pick can prefer a pub whose estimate beats the target's real route. Picks never move by themselves, so this shows only at retakes and passage throws.
- Until App Attest, install keys cost nothing to make, so the server's per-phone limits are per key and a script can bypass them (harbour-api.md:265). `CHARTS_INSTALL_KEYS=true` is for testing only. Charts Keychain items, like the harbour's, outlive deleting the app.
- Third-party attributions: the Places policies page says the logo alone isn't proper attribution when Google provides third-party attribution, but doesn't state the exact form (read 19 December 2026). The one-line 'Google Maps · provider' design is Claude's reading.
- Several terms readings are Claude's, not a lawyer's: VoiceOver and driving times, whether 30 minutes in memory counts as a cache, and whether the snapped origin and tile are personal data (google.md:84, 72, 87).
- The demo stub's answers are built with the core's own wire types, so field-name drift between app and server is caught only by the Linux ChartsWireTests against charts.json, not by the CI shots.

### Open questions

- Labels and visibility for the three choices: "Google Maps" / "Apple Maps" / "Google Places key" (Claude's default). Should the pasted-key choice stay in release builds, or move to DEBUG only once the Worker is live?
- Consent: is a confirmation dialog on choosing Google Maps in Settings enough for 'express, prior' consent during testing? The final words, and consent at first launch once Google is the default, are the owner's (and a lawyer's).
- The 30-minute life: for the Worker source only (this design) or the dev path too? Owner's call, weighed against about four times the requests (plan.md:41).
- Credit placement: Google's outlined logo flat on the brass (default), or a flat navy inset under the white logo? Also, should the App Review demo show the credit? Today it doesn't, because its traits are `.demo`.
- Times: one mode per call, the passage's (default), or walk and drive together at each new target, which is one server call but two Google routes? Are the reuse limits right: 250 m / 15 min on foot, 1 km / 10 min by road?
- `openNow`: true (google.md's lean) or false, until the live test shows how Text Search treats places with no hours.
- Should switching away from Google Maps send the charts leave (`/v1/leave` with the charts key) and forget it? The default keeps it, so toggling doesn't mint new server-side night IDs.
- On attest_required (no App Attest yet) or not_configured, should the app fall back to Apple Maps automatically? The default is no: it says why and keeps the user's choice.
- Should the app keep a margin under the server's 10 a minute (say 9) against reordered arrivals, or raise both to 20 together (plan.md:42)?
- How exactly to show third-party data providers alongside Google's credit. This needs Google's own attribution guidance for Places (New) `attributions`.
