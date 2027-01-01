// ブラウザ版 (web/hopla.js) で、窓の大きさを変えた後もクリックの位置がずれないかを確かめる
//   使い方: node tests/web_mouse_test.js [hopla.js]   (Playwright と Chromium が要る。既定は web/hopla.js)
//   前は窓を広げると GLFW が古い大きさのままで、クリックが左上へずれて右下のボタンが押せなかった
const { chromium } = require('playwright');
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const engine = path.resolve(process.argv[2] || path.join(ROOT, 'web/hopla.js'));
const site = fs.mkdtempSync(path.join(os.tmpdir(), 'hopla-web-'));
fs.copyFileSync(path.join(ROOT, 'web/index.html'), path.join(site, 'index.html'));
fs.copyFileSync(engine, path.join(site, 'hopla.js'));
execFileSync('python3', [path.join(ROOT, 'tools/gen_font_js.py'), path.join(ROOT, 'assets/fonts/BIZUDPGothic-Regular.ttf'), path.join(site, 'font-data.js')]);

// 800×600 のゲーム。クリックした所を console に出す
const GW = 800, GH = 600;
const main = 'function update()\n  if mouse_pressed("left") then print("CLICK " .. math.floor(mouse_x()) .. " " .. math.floor(mouse_y())) end\nend\n' +
             'function draw() rect(mouse_x() - 5, mouse_y() - 5, 10, 10, "red") end\n';
const name = Buffer.from('main.lua'), body = Buffer.from(main);
const head = Buffer.alloc(8); head.write('HPAK'); head.writeUInt32LE(1, 4);
const nl = Buffer.alloc(2); nl.writeUInt16LE(name.length);
const sz = Buffer.alloc(4); sz.writeUInt32LE(body.length);
fs.writeFileSync(path.join(site, 'game-data.js'), 'window.HOPLA_GAME="' + Buffer.concat([head, nl, name, sz, body]).toString('base64') + '";\n');

// 画面の点 (x, y) がゲームのどこに当たるはずか (黒帯をつけて縦横比を保つ)
function expect(vw, vh, x, y) {
  const s = Math.min(vw / GW, vh / GH), ox = (vw - GW * s) / 2, oy = (vh - GH * s) / 2;
  return [(x - ox) / s, (y - oy) / s];
}

let failures = 0;
async function run(dpr) {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1100, height: 620 }, deviceScaleFactor: dpr });
  let last = null;
  p.on('console', m => { if (m.text().startsWith('CLICK')) last = m.text().split(' ').slice(1).map(Number); });
  p.on('pageerror', e => { console.log('NG ページのエラー: ' + e.message); failures++; });
  await p.goto('file://' + path.join(site, 'index.html'));
  await p.waitForSelector('#start', { state: 'visible', timeout: 30000 });
  await p.click('#start');
  await p.waitForTimeout(3500);   // 起動画面 (Made with Hopla) が終わるまで
  const sizes = [[1100, 620], [1536, 730], [700, 900], [1280, 720]];
  for (const [vw, vh] of sizes) {
    await p.setViewportSize({ width: vw, height: vh });
    await p.waitForTimeout(600);
    for (const [fx, fy] of [[0.9, 0.9], [0.5, 0.5], [0.15, 0.2]]) {
      const x = Math.round(vw * fx), y = Math.round(vh * fy), want = expect(vw, vh, x, y);
      last = null;
      await p.mouse.move(x, y); await p.waitForTimeout(120);
      await p.mouse.down(); await p.waitForTimeout(80); await p.mouse.up(); await p.waitForTimeout(250);
      const ok = last && Math.abs(last[0] - want[0]) <= 3 && Math.abs(last[1] - want[1]) <= 3;
      if (!ok) failures++;
      console.log(`${ok ? 'OK' : 'NG'} 倍率${dpr} 窓 ${vw}x${vh} 点 (${x},${y}) → ゲーム ${last ? last.join(',') : 'クリックなし'} (期待 ${want.map(Math.round).join(',')})`);
    }
  }
  await b.close();
}

(async () => {
  await run(1);
  await run(2);
  fs.rmSync(site, { recursive: true, force: true });
  console.log(`${failures} failure(s)`);
  process.exit(failures ? 1 : 0);
})();
