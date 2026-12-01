import puppeteer from 'puppeteer-core';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
// Re-export the Hallowmere slice from the web game into this Godot project, and take the web
// reference shots at the six look-test viewpoints (compare/web).
//
//   cd tools/web_export && npm install && node godotref.mjs [outDir]
//
// Needs the web game (repo `bowhunter`, branch feedback-1, src/exportslice.js) served by Vite:
// `npx vite --port 5317` in that repo. Env overrides: WEB_URL (default http://localhost:5317),
// CHROME (path to a Chrome/Chromium binary; defaults per platform below).
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const OUT = process.argv[2] || path.join(ROOT, 'assets', 'slice');
const SHOTS = path.join(ROOT, 'compare', 'web');
const WEB_URL = process.env.WEB_URL || 'http://localhost:5317';
const CHROME = process.env.CHROME || {
  darwin: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  win32: 'C:/Program Files/Google/Chrome/Application/chrome.exe',
  linux: '/usr/bin/google-chrome',
}[process.platform];
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(SHOTS, { recursive: true });
export const VIEWS = { square: [4, 18], oak: [10, 15], door: [-15, -38], nave: [4, -37], graveyard: [24, -24], shore: [-17, -42] };
const ZOMBIES = [[6.5, 20.5], [12.5, 16.8], [22, -22.5]];
const gpu = process.platform === 'darwin' ? ['--use-angle=metal'] : [];
const browser = await puppeteer.launch({ executablePath: CHROME, headless: 'new', args: [...gpu, '--enable-gpu', '--ignore-gpu-blocklist', '--window-size=1280,800'] });
const page = await browser.newPage();
await page.setViewport({ width: 1280, height: 800, deviceScaleFactor: 1 });
page.on('pageerror', (e) => console.log('[pageerror]', e.message));
page.on('console', (m) => m.type() === 'error' && console.log('[console]', m.text()));
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const ev = (fn, ...a) => page.evaluate(fn, ...a);
await page.goto(`${WEB_URL}/?map=hallowmere&export`, { waitUntil: 'networkidle0' });
await wait(800);
await page.mouse.click(640, 400);
await wait(300);
await page.mouse.move(640, 760); // hunter faces down-screen (toward the camera)
await ev(async (ZOMBIES) => {
  game.hurtPlayer = () => {};
  game.wave.timer = 9999;
  for (const g of game.map.gates) game.openGate(g);
  const cam = game.updateCamera.bind(game);
  game.updateCamera = (dt) => {
    game.aimPoint.set(game.player.pos.x, 1.15, game.player.pos.z);
    cam(dt);
  };
  for (const [x, z] of ZOMBIES) {
    game.spawnZombie('walker', 500);
    const zz = game.zombies[game.zombies.length - 1];
    zz.rise = 0;
    zz.pos.set(x, 0, z);
    zz.vel.set(0, 0, 0);
  }
  await new Promise((r) => setTimeout(r, 400));
  for (const zz of game.zombies) zz.update = () => {};
  for (const z of game.map.lit) for (const l of game.map.zoneLights[z]) l.light.intensity = l.peak;
  for (const el of document.querySelectorAll('body > *')) if (el.id !== 'app') el.style.display = 'none';
  for (const el of document.querySelectorAll('#app > *')) if (el.tagName !== 'CANVAS') el.style.display = 'none';
}, ZOMBIES);
for (const [name, [x, z]] of Object.entries(VIEWS)) {
  await ev((x, z) => { game.player.pos.set(x, 0, z); game.player.vel.set(0, 0, 0); game.camTarget.set(x, 0, z); }, x, z);
  await wait(1600);
  await page.screenshot({ path: `${SHOTS}/${name}.png` });
  console.log('shot', name);
}
// the hunter stands at the start of the slice for the export (pose: idle)
// the comparison zombies stay out of the export (the Godot game spawns its own)
await ev(() => { for (const zz of game.zombies) zz.root.removeFromParent(); game.zombies.length = 0; game.player.pos.set(4, 0, 18); game.player.vel.set(0, 0, 0); });
await wait(1200);
const res = await ev(async () => {
  while (!window.exportSlice) await new Promise((r) => setTimeout(r, 50));
  const { slice, hunter, zombies, meta } = await window.exportSlice();
  const b64 = (u8) => { let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000)); return btoa(s); };
  return { slice: b64(slice), hunter: b64(hunter), zombies: b64(zombies), meta: JSON.stringify(meta) };
});
fs.writeFileSync(`${OUT}/slice.glb`, Buffer.from(res.slice, 'base64'));
fs.writeFileSync(`${OUT}/hunter.glb`, Buffer.from(res.hunter, 'base64'));
fs.writeFileSync(`${OUT}/zombies.glb`, Buffer.from(res.zombies, 'base64'));
fs.writeFileSync(`${OUT}/meta.json`, res.meta);
const meta = JSON.parse(res.meta);
console.log('slice.glb', (fs.statSync(`${OUT}/slice.glb`).size / 1e6).toFixed(2), 'MB; groups', meta.groups.length, 'materials', meta.materials.length, 'tris', meta.groups.reduce((a, g) => a + g.tris, 0));
console.log('lights', meta.lights.length, 'sprites', meta.sprites.length, 'textures', meta.textures.length, 'colliders', meta.colliders.length, 'roofs', Object.keys(meta.roofs).join(','));
console.log('kinds', [...new Set(meta.materials.map((m) => m.kind))].join(','), 'fade', meta.materials.filter((m) => m.fade).length, 'cut', meta.materials.filter((m) => m.cut).length);
await browser.close();
