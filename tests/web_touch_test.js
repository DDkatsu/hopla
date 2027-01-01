// ブラウザ版 (web/hopla.js) で touch_id・touch_pressed を確かめる (2 本の指)
//   使い方: node tests/web_touch_test.js [hopla.js]   (Playwright と Chromium が要る。既定は web/hopla.js)
//   - 触れ始めたフレームだけ touch_pressed が true。押したまま滑らせても true にならない
//   - 2 本目の指は別の番号。2 本目を離しても、1 本目が押し直しにならない
const { chromium } = require('playwright');
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const engine = path.resolve(process.argv[2] || path.join(ROOT, 'web/hopla.js'));
const site = fs.mkdtempSync(path.join(os.tmpdir(), 'hopla-web-'));
fs.copyFileSync(path.join(ROOT, 'web/index.html'), path.join(site, 'index.html'));
fs.copyFileSync(engine, path.join(site, 'hopla.js'));
execFileSync('python3', [path.join(ROOT, 'tools/gen_font_js.py'), path.join(ROOT, 'assets/fonts/BIZUDPGothic-Regular.ttf'), path.join(site, 'font-data.js')]);

const main = 'config = { width = 800, height = 600, touch_pad = "off" }\n' +
  'function update()\n  for i = 1, touch_count() do\n    if touch_pressed(i) then print("PRESS " .. touch_id(i) .. " " .. math.floor(touch_x(i))) end\n  end\n' +
  '  if touch_pressed(touch_count() + 1) or touch_id(touch_count() + 1) ~= nil then print("BAD out of range") end\nend\n';
const name = Buffer.from('main.lua'), body = Buffer.from(main);
const head = Buffer.alloc(8); head.write('HPAK'); head.writeUInt32LE(1, 4);
const nl = Buffer.alloc(2); nl.writeUInt16LE(name.length);
const sz = Buffer.alloc(4); sz.writeUInt32LE(body.length);
fs.writeFileSync(path.join(site, 'game-data.js'), 'window.HOPLA_GAME="' + Buffer.concat([head, nl, name, sz, body]).toString('base64') + '";\n');

(async () => {
  let failures = 0;
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await b.newContext({ viewport: { width: 800, height: 600 }, hasTouch: true, isMobile: true });
  const p = await ctx.newPage();
  const log = [];
  p.on('console', m => { const t = m.text(); if (t.startsWith('PRESS') || t.startsWith('BAD') || /lua:|traceback/.test(t)) log.push(t); });
  p.on('pageerror', e => { console.log('NG ページのエラー: ' + e.message); failures++; });
  await p.goto('file://' + path.join(site, 'index.html'));
  await p.waitForSelector('#start', { state: 'visible', timeout: 30000 });
  await p.click('#start');
  await p.waitForTimeout(3500);   // 起動画面が終わるまで
  const cdp = await ctx.newCDPSession(p);
  const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([id, x, y]) => ({ id, x, y })) });
  const step = async (label, type, pts, want) => {
    log.length = 0;
    await touch(type, pts); await p.waitForTimeout(300);
    const press = log.filter(t => t.startsWith('PRESS'));
    const bad = log.filter(t => !t.startsWith('PRESS'));
    const ok = press.length === want && bad.length === 0;
    if (!ok) failures++;
    console.log(`${ok ? 'OK' : 'NG'} ${label}: ${log.join(' / ') || '(なし)'} (PRESS ${want} 回のはず)`);
    return press;
  };
  const a = await step('1 本目で触る', 'touchStart', [[1, 100, 300]], 1);
  await step('1 本目を押したまま滑らせる', 'touchMove', [[1, 200, 300]], 0);
  await step('もう少し滑らせる', 'touchMove', [[1, 300, 320]], 0);
  const c = await step('2 本目で触る (1 本目は押したまま)', 'touchStart', [[1, 300, 320], [2, 600, 300]], 1);
  if (a[0] && c[0] && a[0].split(' ')[1] === c[0].split(' ')[1]) { failures++; console.log('NG 2 本目が 1 本目と同じ番号: ' + a[0] + ' / ' + c[0]); }
  if (c[0] && !(Number(c[0].split(' ')[2]) > 500)) { failures++; console.log('NG 触れ始めた指の位置がちがう: ' + c[0]); }
  // CDP は一覧に無くなった指を離したことにする (touchEnd は全部の指を離す)
  await step('2 本目を離す (1 本目は押したまま)', 'touchMove', [[1, 300, 320]], 0);
  await step('1 本目を滑らせる', 'touchMove', [[1, 350, 320]], 0);
  await step('1 本目も離す', 'touchEnd', [], 0);
  await step('もう一度触る', 'touchStart', [[3, 400, 300]], 1);
  await touch('touchEnd', []);
  await b.close();
  fs.rmSync(site, { recursive: true, force: true });
  console.log(`${failures} failure(s)`);
  process.exit(failures ? 1 : 0);
})();
