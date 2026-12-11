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

// 3. Admiralty Chart: a chart on its rollers, a four-point rose in one
// corner and rhumb lines running out of it, inside a neat line.
EMBLEMS.admiraltyChart = {
  name: 'Admiralty Chart', subject: 'a chart on rollers with a rose and rhumb lines',
  ops: [
    ['+', ['rect', 17, 21, 66, 58]],
    ['+', ['rrect', 11, 14, 78, 10, 5]],
    ['+', ['rrect', 11, 76, 78, 10, 5]],
    ['-', ['stroke', 'M 13 19 L 87 19', 1.4, 'round']],
    ['-', ['stroke', 'M 13 81 L 87 81', 1.4, 'round']],
    ['-', ['stroke', 'M 22.5 29 L 77.5 29 L 77.5 71 L 22.5 71 Z', 1.8, 'round']],
    ['-', ['circle', 38, 50, 14]],
    ['+', ['poly', [[38, 38], [41, 47], [50, 50], [41, 53], [38, 62], [35, 53], [26, 50], [35, 47]]]],
    ['-', ['stroke', 'M 52.5 50 L 73 50', 1.8, 'round']],
    ['-', ['stroke', 'M 50.5 42.5 L 73 33.5', 1.8, 'round']],
    ['-', ['stroke', 'M 50.5 57.5 L 73 66.5', 1.8, 'round']],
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

// 5. Long Haul: a capstan, its bars shipped, for the long pull.
EMBLEMS.longHaul = {
  name: 'Long Haul', subject: 'a capstan with its bars shipped',
  ops: [
    ['+', ['stroke', 'M 8 26 L 33 20', 7, 'round']],
    ['+', ['stroke', 'M 92 26 L 67 20', 7, 'round']],
    ['+', ['rrect', 26, 11, 48, 19, 5]],
    ['-', ['rect', 26, 18, 48, 2]],
    ['+', ['path', 'M 31 30 L 69 30 C 58 42 58 56 69 68 L 31 68 C 42 56 42 42 31 30 Z']],
    ['+', ['rrect', 24, 68, 52, 8, 2]],
    ['+', ['rrect', 18, 76, 64, 9, 2.5]],
    ['-', ['rect', 26, 29.2, 48, 1.8]],
    ['-', ['rect', 24, 67.2, 52, 1.8]],
    ['-', ['rect', 18, 75.2, 64, 1.6]],
    ['-', ['stroke', 'M 41 33 C 47 43 47 55 41 65', 2, 'round']],
    ['-', ['stroke', 'M 59 33 C 53 43 53 55 59 65', 2, 'round']],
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

// 8. Crossing the Line: a trident, the old sign of crossing the Line, over
// a double rule. Here the line is a border.
EMBLEMS.crossingTheLine = {
  name: 'Crossing the Line', subject: 'a trident over a double rule',
  ops: [
    ['+', ['rect', 5, 60, 90, 4.6]],
    ['+', ['rect', 5, 67.5, 90, 2]],
    ['-', ['rect', 43.5, 56, 13, 16]],
    ['+', ['rect', 47.5, 15, 5, 70]],
    ['+', ['rrect', 45, 84, 10, 8, 2]],
    ['+', ['poly', [[43, 19], [50, 4], [57, 19], [52.5, 16.5], [47.5, 16.5]]]],
    ['+', ['stroke', 'M 25 39 Q 50 49 75 39', 5, 'round']],
    ['+', ['stroke', 'M 26.5 39.5 Q 22.5 28 24.5 17', 5, 'round']],
    ['+', ['poly', [[18.5, 21], [24, 6], [30.5, 20], [26.5, 18.5], [22, 18.5]]]],
    ['+', ['stroke', 'M 73.5 39.5 Q 77.5 28 75.5 17', 5, 'round']],
    ['+', ['poly', [[69.5, 20], [76, 6], [81.5, 21], [78, 18.5], [73.5, 18.5]]]],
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

// 12. Blue Nose: an ice crystal, six arms with two pairs of branches each.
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
  EMBLEMS.blueNose = {
    name: 'Blue Nose', subject: 'an ice crystal',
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
