// Record a scene of the web build frame by frame, for flash_check.py.
//   node tool/qa/record_scene.js <url> <out_dir> [seconds] [skip_seconds]
// Frames come from Chrome's screencast (every painted frame, with its
// timestamp), saved as <ms>.jpg. Taps the screen once at the start so the
// game can play sound/haptics, then leaves it alone (demo scenes run
// themselves).
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const [url, out, secs = '8', skip = '3'] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 360, height: 640 } });
  await page.goto(url, { waitUntil: 'load' });
  await page.waitForTimeout(+skip * 1000);
  const cdp = await page.context().newCDPSession(page);
  let t0 = null, n = 0;
  cdp.on('Page.screencastFrame', async (f) => {
    const ms = f.metadata.timestamp * 1000;
    if (t0 === null) t0 = ms;
    fs.writeFileSync(`${out}/${(ms - t0).toFixed(1)}.jpg`, Buffer.from(f.data, 'base64'));
    n++;
    await cdp.send('Page.screencastFrameAck', { sessionId: f.sessionId }).catch(() => {});
  });
  await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 80, everyNthFrame: 1 });
  await page.waitForTimeout(+secs * 1000);
  await cdp.send('Page.stopScreencast');
  console.log(`${out}: ${n} frames`);
  await browser.close();
})();
