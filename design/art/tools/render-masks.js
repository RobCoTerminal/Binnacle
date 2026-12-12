// Ideal form masks (white on clear) from the mock-up's own form paths, at 2048 px.
const { chromium } = require('playwright'); const path = require('path'); const fs = require('fs');
(async () => {
  const out = process.argv[2]; const b = await chromium.launch(); const p = await b.newPage();
  await p.goto('file://' + path.resolve(__dirname, '../../keepsakes.html') + '?mode=pins');
  const r = await p.evaluate(() => { const S = 2048, res = {};
    for (const f of ['roundel', 'shield', 'lozenge', 'star']) { const c = document.createElement('canvas'); c.width = S; c.height = S;
      const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fill(formPath(f, 0, 0, S)); res[f] = c.toDataURL(); }
    return res; });
  for (const [k, v] of Object.entries(r)) fs.writeFileSync(`${out}/mask-${k}.png`, Buffer.from(v.split(',')[1], 'base64'));
  await b.close();
})();
