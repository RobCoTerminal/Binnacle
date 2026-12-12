// Renders each pin, the two insignia bases and the seal as flat working drawings
// (gilt body, enamel field, cloison line, emblem silhouette) from the app's own geometry.
const { chromium } = require('playwright'); const path = require('path');
const fs = require('fs');
(async () => {
  const out = process.argv[2];
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto('file://' + path.resolve(__dirname, '../../keepsakes.html') + '?mode=pins');
  const shots = await page.evaluate(() => {
    const S = 1024, res = {};
    const flat = { gilt: '#B08A55', giltLine: '#C9A56B', oxidised: '#3B2A17' };
    function canvasFor() { const c = document.createElement('canvas'); c.width = S; c.height = S; return c; }
    function emblem(g, key, cx, cy, box, fill) {
      const m = emblemMask(key, box);
      g.drawImage(tinted(m, fill), cx - box / 2, cy - box / 2);
    }
    for (const key of ORDER) {
      const st = PINS[key], c = canvasFor(), g = c.getContext('2d');
      const s = S * 0.86, cx = S / 2, cy = S / 2, x = cx - s / 2, y = cy - s / 2;
      const outer = formPath(st.form, x, y, s);
      g.fillStyle = flat.gilt; g.fill(outer);
      if (st.form === 'star') {
        const mr = s * 0.335;
        g.fillStyle = flat.giltLine; g.fill(pathCircle(cx - mr, cy - mr, 2 * mr));
        const er = mr * 0.84;
        g.fillStyle = st.enamel; g.fill(pathCircle(cx - er, cy - er, 2 * er));
      } else {
        const inset = s * 0.085;
        g.fillStyle = st.enamel; g.fill(formPath(st.form, x + inset, y + inset, s - 2 * inset));
        const ci = s * 0.13;
        g.lineWidth = s * 0.011; g.strokeStyle = flat.giltLine; g.stroke(formPath(st.form, x + ci, y + ci, s - 2 * ci));
      }
      const b = EMBLEM_BOX[st.form];
      emblem(g, key, cx, cy + b.dy * s, b.k * s, st.finish === 'oxidised' ? flat.oxidised : flat.giltLine);
      res[key] = c.toDataURL('image/png');
    }
    for (const officer of [false, true]) {
      const c = canvasFor(), g = c.getContext('2d'), s = S * 0.86, cx = S / 2, cy = S / 2;
      g.fillStyle = flat.gilt; g.fill(pathCircle(cx - s / 2, cy - s / 2, s));
      if (officer) {
        const ro = s * 0.468; g.strokeStyle = '#3D2B16'; g.lineCap = 'butt';
        g.lineWidth = s * 0.008; g.beginPath(); g.arc(cx, cy, ro, 0, Math.PI * 2); g.stroke();
        for (const [step, skip, len, width] of [[5, 10, 0.03, 0.007], [10, 30, 0.045, 0.01], [30, 0, 0.065, 0.014]]) {
          g.lineWidth = s * width; g.beginPath();
          for (let deg = 0; deg < 360; deg += step) {
            if (skip && deg % skip === 0) continue;
            const a = deg * Math.PI / 180, sn = Math.sin(a), cs = -Math.cos(a);
            g.moveTo(cx + sn * ro, cy + cs * ro); g.lineTo(cx + sn * (ro - s * len), cy + cs * (ro - s * len));
          }
          g.stroke();
        }
      }
      const fr = s * (officer ? 0.385 : 0.40);
      g.fillStyle = P.navy; g.fill(pathCircle(cx - fr, cy - fr, 2 * fr));
      emblem(g, 'anchor', cx, cy + s * 0.005, s * 0.52, flat.giltLine);
      res[officer ? 'insigniaOfficer' : 'insigniaRating'] = c.toDataURL('image/png');
    }
    // the compass rose of Boxing the Compass, alone, as the seal's device reference
    { const c = canvasFor(), g = c.getContext('2d'); g.fillStyle = '#7A1A1C'; g.beginPath(); g.arc(S/2, S/2, S*0.43, 0, Math.PI*2); g.fill();
      emblem(g, 'boxingTheCompass', S / 2, S / 2, S * 0.52, '#A8322E'); res.sealRose = c.toDataURL('image/png'); }
    return res;
  });
  for (const [k, v] of Object.entries(shots)) fs.writeFileSync(`${out}/${k}.png`, Buffer.from(v.split(',')[1], 'base64'));
  await browser.close();
  console.log(Object.keys(shots).join(' '));
})();
