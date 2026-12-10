// Renders the canvas mock-up to PNGs: the app icon and two preview screens.
// Usage: node design/render.js
const path = require('path');
const { chromium } = require('playwright');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  const file = 'file://' + path.resolve(__dirname, 'mock.html');
  const shots = [
    { query: '?mode=icon', out: '../Binnacle/Assets.xcassets/AppIcon.appiconset/AppIcon.png', size: [1024, 1024] },
    { query: '?mode=screen&scale=2&patina=0.35', out: 'preview-compass.png', size: [780, 1688] },
    { query: '?mode=screen&scale=2&patina=0.85&course=1', out: 'preview-on-course-weathered.png', size: [780, 1688] },
  ];
  for (const shot of shots) {
    await page.setViewportSize({ width: shot.size[0], height: shot.size[1] });
    await page.goto(file + shot.query);
    await page.waitForFunction(() => document.title === 'ready');
    const canvas = await page.$('canvas');
    await canvas.screenshot({ path: path.resolve(__dirname, shot.out), omitBackground: false });
    console.log('wrote', shot.out);
  }
  await browser.close();
})();
