/* =========================================================
   Study Vault — Motion Graphic Frame-by-Frame Renderer
   Powered by Bang Motion

   Renders every frame deterministically via Chrome DevTools / Puppeteer
   Zero dropped frames, pristine 60fps quality.

   Usage:
     npm install puppeteer-core
     node export-frames.mjs
   ========================================================= */

import puppeteer from 'puppeteer-core';
import { mkdir } from 'node:fs/promises';
import { existsSync } from 'node:fs';

const URL = process.env.URL || 'http://127.0.0.1:5178/index.html?clean=1';
const FPS = Number(process.env.FPS || 60);
const OUT = process.env.OUT || 'frames';
const SCALE = Number(process.env.SCALE || 1); // 1 = 1920x1080

// Auto-detect system chrome path
const CHROME_PATH = process.env.PUPPETEER_EXECUTABLE_PATH || 
  (existsSync('/usr/bin/google-chrome') ? '/usr/bin/google-chrome' :
  (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined));

if (!CHROME_PATH) {
  console.error('Error: Google Chrome or Chromium executable not found.');
  process.exit(1);
}

await mkdir(OUT, { recursive: true });

console.log(`Starting headless browser with ${CHROME_PATH}...`);
const browser = await puppeteer.launch({
  executablePath: CHROME_PATH,
  headless: 'new',
  args: [
    '--enable-gpu',
    '--use-gl=angle',
    '--enable-webgl',
    '--ignore-gpu-blocklist',
    '--no-sandbox',
    '--disable-setuid-sandbox'
  ],
});

const page = await browser.newPage();
await page.setViewport({ width: 1920, height: 1080, deviceScaleFactor: SCALE });

console.log(`Navigating to ${URL}...`);
await page.goto(URL, { waitUntil: 'networkidle0' });

// Wait until OPENER master timeline is ready
await page.waitForFunction('window.OPENER && window.OPENER.ready', { timeout: 30000 });
await page.evaluate(() => document.fonts.ready);
await page.evaluate(() => { window.OPENER.tl.pause(0); });

const DURATION = await page.evaluate(() => window.OPENER.DURATION);
const total = Math.ceil(DURATION * FPS);
console.log(`🎬 Rendering ${total} frames @ ${FPS} fps (${DURATION}s total) into ${OUT}/...`);

for (let i = 0; i < total; i++) {
  const t = i / FPS;

  await page.evaluate(async (time) => {
    window.OPENER.seek(time);
    await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
  }, t);

  await page.screenshot({
    path: `${OUT}/f${String(i).padStart(5, '0')}.png`,
    clip: { x: 0, y: 0, width: 1920, height: 1080 },
    optimizeForSpeed: true,
  });

  if (i % (FPS / 2) === 0 || i === total - 1) {
    const pct = Math.round((i / total) * 100);
    process.stdout.write(`\rProgress: [${pct}%] ${i}/${total} frames (${t.toFixed(2)}s / ${DURATION}s)`);
  }
}

console.log(`\n✅ Render complete: ${total} frames saved to ${OUT}/`);
await browser.close();
