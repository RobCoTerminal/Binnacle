// The pins' emblems, the seal's matrix and the rank's anchor, on a 100 x 100
// grid, y down, as the app's Grid in Emblems.swift draws them.
//
// Each emblem is a list of steps, applied in order to one silhouette:
//   ['+', prim]  adds (union)          ['-', prim]  cuts away (subtracting)
// and each prim is one of
//   ['path', d]                    SVG path data using only M L Q C Z (absolute)
//   ['stroke', d, width, cap]      that path stroked (cap 'round' or 'butt',
//                                  joins round), i.e. Path.strokedPath
//   ['circle', cx, cy, r]   ['rect', x, y, w, h]   ['rrect', x, y, w, h, r]
//   ['poly', [[x, y], ...]]       a closed polygon
// A Swift builder maps M/L/Q/C/Z to move/addLine/addQuadCurve/addCurve/
// closeSubpath, scaled by Grid.s and offset by Grid.ox/oy.

const EMBLEMS = {};

// 1. First Watch: a ship's bell, struck eight times at the end of the first
// watch, with a crescent moon over its shoulder.
EMBLEMS.firstWatch = {
  name: 'First Watch', subject: "a ship's bell under a crescent moon",
  ops: [
    ['+', ['rrect', 38.5, 9, 11, 12, 4]],
    ['-', ['circle', 44, 14.5, 2.4]],
    ['+', ['path', 'M 30 34 C 30 24 36 19 44 19 C 52 19 58 24 58 34 L 59.5 56 C 60.5 64 64 69 70 71 L 70 77 L 18 77 L 18 71 C 24 69 27.5 64 28.5 56 Z']],
    ['+', ['circle', 44, 84, 5]],
    ['-', ['rect', 16, 36, 46, 2.6]],
    ['-', ['rect', 16, 65, 58, 2.6]],
    ['+', ['circle', 77, 22, 12.5]],
    ['-', ['circle', 83, 17.5, 11]],
  ],
};

// 2. Charted Waters: a pair of dividers, the tool that walks a passage off on
// the chart, one leg at a time.
EMBLEMS.chartedWaters = {
  name: 'Charted Waters', subject: 'a pair of chart dividers',
  ops: [
    ['+', ['poly', [[39.5, 16], [53.5, 21], [27.5, 84], [24, 93], [22.5, 84]]]],
    ['+', ['poly', [[60.5, 16], [46.5, 21], [72.5, 84], [76, 93], [77.5, 84]]]],
    ['+', ['circle', 50, 15, 10]],
    ['-', ['circle', 50, 15, 3.4]],
    ['-', ['stroke', 'M 45 27 L 30 66', 2, 'round']],
    ['-', ['stroke', 'M 55 27 L 70 66', 2, 'round']],
    ['-', ['rect', 18, 75, 64, 2.4]],
  ],
};

// 3. Old Hand: a sextant, the instrument a navigator takes years to use
// well: its frame and graduated arc, the index arm from the pivot down to
// the arc, the index mirror over the pivot, the horizon mirror on the frame
// and the telescope that looks into it.
EMBLEMS.oldHand = {
  name: 'Old Hand', subject: 'a sextant',
  ops: [
    ['+', ['path', 'M 10.3 74.9 C 34.3 91 65.7 91 89.7 74.9 L 83.3 65.3 C 63.2 78.9 36.8 78.9 16.7 65.3 Z']],
    ['+', ['stroke', 'M 50 16 L 16.2 68', 6.4, 'round']],
    ['+', ['stroke', 'M 50 16 L 83.8 68', 6.4, 'round']],
    ['+', ['stroke', 'M 29.3 47.9 C 41.9 56 58.1 56 70.7 47.9', 4, 'round']],
    ['-', ['stroke', 'M 16 72.6 C 36.9 85.1 63.1 85.1 84 72.6', 1.6, 'round']],
    ['-', ['stroke', 'M 20.8 76.2 L 19.4 78.6 M 31.4 81.2 L 30.6 83.8 M 42.6 83.4 L 42.3 86.2 M 57.4 83.4 L 57.7 86.2 M 68.6 81.2 L 69.4 83.8 M 79.2 76.2 L 80.6 78.6', 1.6, 'round']],
    ['+', ['stroke', 'M 50 16 L 65.2 87.4', 5.4, 'round']],
    ['+', ['poly', [[58.5, 72.9], [65.4, 71.4], [69.9, 87.8], [61, 89.7]]]],
    ['+', ['circle', 50, 16, 7]],
    ['-', ['circle', 50, 16, 2.6]],
    ['+', ['rrect', 41, 1.5, 18, 8.5, 1.5]],
    ['-', ['rrect', 38.5, 32.5, 50, 16, 3]],
    ['+', ['rrect', 42, 36, 34, 9, 2.5]],
    ['+', ['rrect', 74.5, 34, 11, 13, 2.5]],
    ['+', ['rrect', 28.5, 30.5, 8, 20, 1.5]],
    ['-', ['stroke', 'M 32.5 34 L 32.5 47', 1.6, 'round']],
  ],
};

// 4. Shore Leave: a double bollard on the quay with a line made fast in a
// figure of eight: tied up somewhere far from home port.
EMBLEMS.shoreLeave = {
  name: 'Shore Leave', subject: 'a quayside bollard with a line made fast',
  ops: [
    ['+', ['rrect', 14, 73, 72, 9, 2]],
    ['+', ['rect', 25, 38, 14, 35]],
    ['+', ['rrect', 22, 31, 20, 8, 3.5]],
    ['+', ['rect', 61, 38, 14, 35]],
    ['+', ['rrect', 58, 31, 20, 8, 3.5]],
    ['-', ['rect', 14, 71.6, 72, 1.6]],
    ['-', ['stroke', 'M 39 47 L 61 60', 9, 'butt']],
    ['+', ['stroke', 'M 39 47 L 61 60', 5, 'butt']],
    ['-', ['stroke', 'M 6 80 Q 9 62 24 60 L 39 60 L 61 47 L 76 47', 9, 'round']],
    ['+', ['stroke', 'M 6 80 Q 9 62 24 60 L 39 60 L 61 47 L 76 47', 5, 'round']],
  ],
};

// 5. Overland: a cairn, the heap of stones walkers add to as they pass, on
// the brow of a hill, and the path that winds up the hillside to it. The
// stones are rough and of different sizes, laid dry and not in courses; the
// path starts inside the hill, so the hill stays one piece, narrows as it
// climbs and breaks into two dots below the cairn.
EMBLEMS.overland = {
  name: 'Overland', subject: 'a cairn beside a hill path',
  ops: [
    ['+', ['path', 'M 3 84 C 8 72 16 58 26 53.6 C 36 50.6 54 50.6 66 54 C 78 57.5 89 65 95 76 C 97.5 80.5 97 84.5 94 85.5 C 66 89.5 30 89.5 6 88 C 3.5 87.7 2.5 86 3 84 Z']],
    ['-', ['path', 'M 36.5 85.3 C 44 84.2 51.5 83.5 58.8 81.5 C 64.3 80 71.6 78.1 73.3 72.7 C 74.6 68.7 66.2 67.8 63.2 64.8 C 62.3 63.9 61.9 62.5 61.4 61.2 Q 60.1 60.2 59.6 61.8 C 60.1 63.6 59.5 65.9 60.8 67.2 C 62.9 69.3 69.6 68.4 68.7 71.3 C 67.5 75.2 61.1 74.4 57.2 75.5 C 50.2 77.4 42.7 76.8 35.5 77.7 Q 39.6 80.8 36.5 85.3 Z']],
    ['-', ['circle', 61.2, 58.2, 0.9]],
    ['-', ['circle', 62.4, 55.4, 0.9]],
    ['-', ['stroke', 'M 19 52.2 L 74 52.2', 2.4, 'butt']],
    ['+', ['path', 'M 21.6 49.8 Q 21 47.2 23.5 46 Q 24.1 44.9 25.3 44.7 L 28.5 44.1 Q 29.8 43.9 29.8 45.2 L 30.1 49.7 Q 30.2 51 28.9 51 L 22.3 51 Q 21 51 21.6 49.8 Z']],
    ['+', ['path', 'M 31.7 49.7 L 31.4 44.5 Q 31.3 43.2 32 42.1 L 33.7 39.4 Q 34.4 38.4 35.7 38.5 L 41 39.1 Q 42.3 39.2 42.5 40.5 L 44 49.7 Q 44.2 51 42.9 51 L 33.1 51 Q 31.8 51 31.7 49.7 Z']],
    ['+', ['path', 'M 45.6 49.7 L 44.3 41.3 Q 44 40 45.2 40.6 L 47.8 42 Q 48.9 42.6 49.6 43.7 L 53.4 49.9 Q 54.1 51 52.8 51 L 47.1 51 Q 45.8 51 45.6 49.7 Z']],
    ['+', ['path', 'M 55.3 49.9 L 51.5 43.7 Q 50.8 42.6 52.1 42.3 L 58.7 41.1 Q 59.9 40.8 61.2 41.3 L 67.7 43.6 Q 68.9 44 69.5 45.2 Q 72 46.8 71.5 49.8 Q 72 51 70.7 51 L 57.2 51 Q 55.9 51 55.3 49.9 Z']],
    ['+', ['path', 'M 25.6 42 Q 25.3 38.9 28 37.4 Q 28.6 36.2 29.8 36.7 L 31.6 37.4 Q 32.8 37.9 32.1 39 L 30.7 41.2 Q 30 42.3 28.7 42.5 L 26.3 42.9 Q 25 43.1 25.6 42 Z']],
    ['+', ['path', 'M 44.2 36.8 L 44.8 33.8 Q 45.1 32.5 46.4 32.8 L 54.3 34.9 Q 55.5 35.2 56.3 36.3 L 57.8 38.4 Q 58.6 39.5 57.3 39.7 L 50.9 40.9 Q 49.6 41.2 48.5 40.5 L 45.1 38.7 Q 43.9 38.1 44.2 36.8 Z']],
    ['+', ['path', 'M 59.7 38.3 L 58.4 36.4 Q 57.6 35.4 58.9 35.5 L 63.6 35.7 Q 64.9 35.8 65.5 37 Q 68 38.1 67.4 40.8 Q 68 42 66.8 41.5 L 61.7 39.8 Q 60.5 39.3 59.7 38.3 Z']],
    ['+', ['path', 'M 30 33.6 Q 29.7 30.6 32.4 29.1 Q 33 28 34.2 27.6 L 38.4 26.3 Q 39.7 25.9 40.4 27 L 42.9 30.6 Q 43.6 31.7 43.4 32.9 L 42.6 36.4 Q 42.4 37.6 41.1 37.5 L 35.5 36.9 Q 34.2 36.7 33 36.2 L 30.6 35.3 Q 29.4 34.8 30 33.6 Z']],
    ['+', ['path', 'M 44.2 29.7 L 42.2 26.7 Q 41.4 25.7 42.7 25.5 L 48 25 Q 49.3 24.8 50.4 25.5 L 53.6 27.3 Q 54.7 28 54.8 29.3 L 55 32.1 Q 55.1 33.4 53.9 33.1 L 46.2 31.1 Q 45 30.8 44.2 29.7 Z']],
    ['+', ['path', 'M 56.7 32.4 L 56.4 29.5 Q 56.4 28.2 57.6 28.1 L 59.6 27.9 Q 60.9 27.8 61.5 28.9 Q 64 30.2 63.5 33 Q 64.1 34.2 62.8 34.1 L 58 33.8 Q 56.7 33.7 56.7 32.4 Z']],
    ['+', ['path', 'M 34.8 24.9 Q 34.3 22.3 36.8 21.5 Q 37.5 20.4 38.8 20.2 L 43.4 19.5 Q 44.7 19.4 45.5 20.4 L 47.1 22.4 Q 47.9 23.4 46.6 23.5 L 41.1 24.1 Q 39.8 24.2 38.6 24.6 L 35.4 25.6 Q 34.1 26 34.8 24.9 Z']],
    ['+', ['path', 'M 49.2 22.4 L 47.7 20.5 Q 46.8 19.5 48.1 19.6 L 54.8 20.2 Q 56.1 20.4 56.8 21.4 Q 59.4 22.4 59.3 25.2 Q 60 26.2 58.7 26.4 L 57 26.5 Q 55.7 26.7 54.6 26 L 51.2 24 Q 50 23.4 49.2 22.4 Z']],
    ['+', ['path', 'M 39.3 17.5 Q 38.9 15.1 41.3 14.6 Q 42 13.5 43.3 13.3 Q 45.8 11.3 48.7 12.7 Q 50 12.5 50.8 13.5 Q 53.7 14.5 54 17.6 Q 54.8 18.6 53.5 18.5 L 46.3 17.8 Q 45 17.7 43.7 17.9 L 39.9 18.4 Q 38.6 18.6 39.3 17.5 Z']],
  ],
};

// 6. Boxing the Compass: an eight-point rose. The cardinal points are split
// like the points of the card's own rose: one half solid, one half drawn in
// outline (NorthMarkShape's convention).
(function () {
  const ops = [];
  const c = 50;
  const at = (deg, r) => { const a = (deg - 90) * Math.PI / 180; return [+(c + r * Math.cos(a)).toFixed(2), +(c + r * Math.sin(a)).toFixed(2)]; };
  for (let k = 0; k < 4; k++) {           // intercardinal points under the cardinals
    const a = 45 + 90 * k;
    ops.push(['+', ['poly', [[c, c], at(a - 45, 8), at(a, 31), at(a + 45, 8)]]]);
  }
  for (let k = 0; k < 4; k++) {           // cardinal points
    const a = 90 * k;
    ops.push(['-', ['poly', [[c, c], at(a - 45, 13.5), at(a, 49), at(a + 45, 13.5)]]]); // a gap round each
    ops.push(['+', ['poly', [[c, c], at(a - 45, 11), at(a, 46)]]]);                 // left half solid
    ops.push(['+', ['stroke', `M ${c} ${c} L ${at(a + 45, 11).join(' ')} L ${at(a, 46).join(' ')} Z`, 2.6, 'round']]); // right half in outline
  }
  ops.push(['+', ['circle', c, c, 6.5]]);
  ops.push(['-', ['circle', c, c, 2.6]]);
  EMBLEMS.boxingTheCompass = {
    name: 'Boxing the Compass', subject: 'an eight-point compass rose',
    procedural: 'Centre (50, 50), angles clockwise from north. Intercardinal points (45°, 135°, 225°, 315°): a kite from the centre to radius 8 at the point\'s angle ±45° and radius 31 at its angle. Cardinal points (0°, 90°, 180°, 270°): first cut a kite of base radius 13.5 and tip radius 49 (the gap that lifts them off the intercardinals), then add the left half (centre, base at angle −45° radius 11, tip at radius 46) solid, and the right half (centre, base at +45° radius 11, tip) stroked 2.6 wide with round joins. Then a hub: circle r 6.5, with a hole r 2.6.',
    ops,
  };
})();

// 7. All Weathers: a sou'wester, its back brim long to shed the rain, and
// the rain.
EMBLEMS.allWeathers = {
  name: 'All Weathers', subject: "a sou'wester in the rain",
  ops: [
    ['+', ['path', 'M 30 59 C 29 45 37 35 50 35 C 63 35 71 45 70 59 Z']],
    ['+', ['path', 'M 7 67 C 11 61 22 58 34 58 L 66 58 C 78 58 86 63 92 71 C 96 77 97 85 96 93 C 89 85 80 79 69 75 C 54 70 30 69 17 70 C 12 70.5 8.5 69.5 7 67 Z']],
    ['-', ['stroke', 'M 28 60 C 40 57 60 57 72 60', 2.4, 'round']],
    ['-', ['stroke', 'M 50 38 L 50 56', 1.8, 'round']],
    ['+', ['stroke', 'M 38 71 Q 41 80 37 90', 2.8, 'round']],
    ['+', ['stroke', 'M 46 71.5 Q 50 81 47 91', 2.8, 'round']],
    ['+', ['stroke', 'M 18 18 L 13 31', 3.4, 'round']],
    ['+', ['stroke', 'M 29 10 L 24 23', 3.4, 'round']],
    ['+', ['stroke', 'M 78 14 L 73 27', 3.4, 'round']],
    ['+', ['stroke', 'M 89 24 L 84 37', 3.4, 'round']],
  ],
};

// 8. Courtesy Flag: a yacht side on, bow to the right (so seen from
// starboard), with a small flag hoisted close up under the starboard
// spreader, as a yacht flies the flag of the country whose waters it's in.
// The flag's hoist is on the mast's line and it flies aft, so the mast stands
// behind it: the gap round the flag breaks the mast above and below it.
EMBLEMS.courtesyFlag = {
  name: 'Courtesy Flag', subject: 'a small flag flown under a spreader',
  ops: [
    ['+', ['path', 'M 4 74 C 30 78.5 66 78.5 96 70.5 L 87 88 C 64 91.5 34 91.5 15 89.5 C 10 89 6.5 83 4 74 Z']],
    ['-', ['stroke', 'M 9 80.5 C 32 84.2 66 84 90.5 77.5', 1.6, 'round']],
    ['+', ['poly', [[45.5, 79], [51.5, 79], [50.7, 7], [46.3, 7]]]],
    ['+', ['rrect', 45.3, 4, 6.4, 4, 1.2]],
    ['+', ['stroke', 'M 49 6 L 94 71.5', 2.6, 'round']],
    ['+', ['stroke', 'M 41.5 34 L 56 30.8', 3.2, 'round']],
    ['-', ['stroke', 'M 54 37.5 C 49 33 43 41.5 37.5 37.5 C 33 34.5 28.5 35 24 37.5 L 24 51.5 C 28.5 49 33 48.5 37.5 51.5 C 43 55.5 49 47 54 51.5 Z', 4.4, 'round']],
    ['+', ['path', 'M 54 37.5 C 49 33 43 41.5 37.5 37.5 C 33 34.5 28.5 35 24 37.5 L 24 51.5 C 28.5 49 33 48.5 37.5 51.5 C 43 55.5 49 47 54 51.5 Z']],
  ],
};

// 9. Northern Waters: a saltire, ridged down each arm, with a lozenge at the
// crossing.
EMBLEMS.northernWaters = {
  name: 'Northern Waters', subject: 'a saltire',
  ops: [
    ['+', ['poly', [[17, 6], [94, 83], [83, 94], [6, 17]]]],
    ['+', ['poly', [[83, 6], [94, 17], [17, 94], [6, 83]]]],
    ['-', ['poly', [[50, 38], [62, 50], [50, 62], [38, 50]]]],
    ['+', ['poly', [[50, 43], [57, 50], [50, 57], [43, 50]]]],
  ],
};

// 10. Scapa Flow: the Old Man of Hoy, the sandstone stack off Orkney's
// west coast, with a low headland beside it and the sea. (Old paintings show
// it on two legs with an arch between; it has stood on one since a storm took
// the other, so no arch.)
EMBLEMS.scapaFlow = {
  name: 'Scapa Flow', subject: 'the Old Man of Hoy, a sea stack',
  ops: [
    ['+', ['path', 'M 2 82 L 2 56 Q 8 52 14 54 L 20 62 L 23 72 L 27 82 Z']],
    ['+', ['path', 'M 40 82 L 38.5 62 C 37.5 50 40 38 42 27 L 43.5 16 C 45 11.5 53 11.5 55 16 L 57 30 C 59 42 61 54 60.5 66 L 62 82 Z']],
    ['-', ['stroke', 'M 41.5 28.5 L 57 29.5', 1.6, 'round']],
    ['-', ['stroke', 'M 39 41 L 59 42', 1.6, 'round']],
    ['-', ['stroke', 'M 38.5 53 L 60.5 54.5', 1.6, 'round']],
    ['-', ['stroke', 'M 38.5 65 L 61 66', 1.6, 'round']],
    ['-', ['stroke', 'M 3 68 L 22 70', 1.6, 'round']],
    ['+', ['stroke', 'M 4 89 C 14 84 22 84 32 89 C 42 94 50 94 60 89 C 70 84 80 84 96 89', 4.6, 'round']],
  ],
};

// 11. Sixty North: a lighthouse on its rock, the sixtieth parallel behind it.
EMBLEMS.sixtyNorth = {
  name: 'Sixty North', subject: 'a lighthouse on a rock, the sixtieth parallel behind it',
  ops: [
    ['+', ['rect', 3, 51, 94, 2.6]],
    ['-', ['path', 'M 37.5 33 L 62.5 33 L 66.5 79 L 33.5 79 Z']],
    ['+', ['path', 'M 41 33 L 59 33 L 63 78 L 37 78 Z']],
    ['+', ['rect', 37.5, 29, 25, 4.5]],
    ['+', ['rect', 42.5, 18, 15, 11]],
    ['+', ['path', 'M 42.5 18.5 Q 50 8 57.5 18.5 Z']],
    ['+', ['rect', 49, 6, 2, 5]],
    ['-', ['rect', 44.8, 20.2, 4.4, 6.6]],
    ['-', ['rect', 50.8, 20.2, 4.4, 6.6]],
    ['-', ['rrect', 47, 67, 6, 11.5, 3]],
    ['-', ['rect', 48.5, 43, 3, 5]],
    ['+', ['path', 'M 12 93 L 22 81 L 33 77.5 L 67 77.5 L 79 81 L 89 93 Z']],
    ['-', ['rect', 30, 76.4, 40, 1.6]],
  ],
};

// 12. Arctic Circle: an ice crystal, six arms with two pairs of branches each.
(function () {
  const ops = [];
  const c = 50;
  const at = (deg, r) => { const a = (deg - 90) * Math.PI / 180; return [+(c + r * Math.cos(a)).toFixed(2), +(c + r * Math.sin(a)).toFixed(2)]; };
  for (let k = 0; k < 6; k++) {
    const a = 60 * k;
    ops.push(['+', ['stroke', `M ${c} ${c} L ${at(a, 44).join(' ')}`, 6, 'round']]);
    for (const [r, len] of [[22, 14], [34, 10]]) {
      const base = at(a, r);
      for (const side of [-1, 1]) {
        const dir = a + side * 55;
        const ar = (dir - 90) * Math.PI / 180;
        const tip = [+(base[0] + len * Math.cos(ar)).toFixed(2), +(base[1] + len * Math.sin(ar)).toFixed(2)];
        ops.push(['+', ['stroke', `M ${base.join(' ')} L ${tip.join(' ')}`, 4.5, 'round']]);
      }
    }
  }
  const hex = (r) => Array.from({ length: 6 }, (_, k) => at(30 + 60 * k, r));
  ops.push(['+', ['poly', hex(11)]]);
  ops.push(['-', ['poly', hex(5.5)]]);
  EMBLEMS.arcticCircle = {
    name: 'Arctic Circle', subject: 'an ice crystal',
    procedural: 'Centre (50, 50), angles clockwise from north. Six arms at k·60°: a line from the centre to radius 44, stroked 6 wide with round caps. On each arm, at radius 22 and 34, two branches at the arm\'s angle ±55°, 14 and 10 long, stroked 4.5 wide with round caps. A hexagon of circumradius 11 (vertices at 30° + k·60°) over the centre, with a hexagonal hole of circumradius 5.5.',
    ops,
  };
})();

// The seal's matrix: a binnacle, the stand the compass lives in, with its
// hood, its two correcting spheres and its pedestal. Pressed into the wax.
EMBLEMS.sealMatrix = {
  name: 'Sealed orders', subject: 'a binnacle pressed into red wax',
  ops: [
    ['+', ['circle', 50, 18.5, 3.2]],
    ['+', ['path', 'M 32 44 C 32 30 40 21 50 21 C 60 21 68 30 68 44 Z']],
    ['-', ['rrect', 44, 29, 12, 8, 2]],
    ['+', ['rrect', 28.5, 43, 43, 7.5, 1.5]],
    ['+', ['rect', 21, 45, 10, 3.8]],
    ['+', ['rect', 69, 45, 10, 3.8]],
    ['+', ['circle', 14.5, 46.9, 9]],
    ['+', ['circle', 85.5, 46.9, 9]],
    ['+', ['path', 'M 38.5 50.5 L 61.5 50.5 L 58.5 58 C 56 66 56 72 60 80 L 40 80 C 44 72 44 66 41.5 58 Z']],
    ['+', ['rrect', 27, 80, 46, 8.5, 2]],
    ['-', ['rect', 28.5, 49.6, 43, 1.6]],
    ['-', ['rect', 27, 79.2, 46, 1.6]],
  ],
};

// The rank's anchor, as AnchorShape draws it today.
EMBLEMS.anchor = {
  name: 'Anchor', subject: 'an anchor',
  ops: [
    ['+', ['stroke', 'M 58 12 C 58 16.4 54.4 20 50 20 C 45.6 20 42 16.4 42 12 C 42 7.6 45.6 4 50 4 C 54.4 4 58 7.6 58 12 Z', 5, 'round']],
    ['+', ['rrect', 46.5, 19, 7, 68, 2]],
    ['+', ['rrect', 27, 27, 46, 6.5, 3.25]],
    ['+', ['stroke', 'M 80.43 65.89 Q 73 85 50 88 Q 27 85 19.57 65.89', 6.5, 'butt']],
    ['+', ['poly', [[88, 55], [75, 63], [86, 75]]]],
    ['+', ['poly', [[12, 55], [25, 63], [14, 75]]]],
  ],
};

if (typeof module !== 'undefined') module.exports = EMBLEMS;
