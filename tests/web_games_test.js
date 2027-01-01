// 同梱の見本ゲーム (games/) を、ブラウザ版のエンジン (web/hopla.js) で 1 本ずつ動かして確かめる
//   使い方: node tests/web_games_test.js [hopla.js] [写真を置くフォルダ]   (Playwright と Chromium が要る)
//   見ること: 起動してキーとクリックを受けても Lua のエラー・ページのエラー・WebGL のエラーが出ないこと
//   (書き出しと同じ形: ゲームのフォルダを HPAK にまとめて game-data.js にする。export/ と . で始まる物は入れない)
const { chromium } = require('playwright');
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const engine = path.resolve(process.argv[2] || path.join(ROOT, 'web/hopla.js'));
const shots = process.argv[3] ? path.resolve(process.argv[3]) : null;
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'hopla-webgames-'));
const font = path.join(work, 'font-data.js');
execFileSync('python3', [path.join(ROOT, 'tools/gen_font_js.py'), path.join(ROOT, 'assets/fonts/BIZUDPGothic-Regular.ttf'), font]);
if (shots) fs.mkdirSync(shots, { recursive: true });

function pack(dir) {
  const parts = [], files = [];
  (function walk(d, rel) {
    for (const n of fs.readdirSync(d).sort()) {
      if (n.startsWith('.') || (!rel && n === 'export')) continue;
      const full = path.join(d, n), r = rel ? rel + '/' + n : n;
      if (fs.statSync(full).isDirectory()) walk(full, r); else files.push([r, fs.readFileSync(full)]);
    }
  })(dir, '');
  const head = Buffer.alloc(8); head.write('HPAK'); head.writeUInt32LE(files.length, 4); parts.push(head);
  for (const [r, d] of files) {
    const nb = Buffer.from(r), nl = Buffer.alloc(2), sz = Buffer.alloc(4);
    nl.writeUInt16LE(nb.length); sz.writeUInt32LE(d.length);
    parts.push(nl, nb, sz, d);
  }
  return 'window.HOPLA_GAME="' + Buffer.concat(parts).toString('base64') + '";\n';
}

(async () => {
  const games = fs.readdirSync(path.join(ROOT, 'games')).filter(n => fs.existsSync(path.join(ROOT, 'games', n, 'project.lua')));
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  let failures = 0;
  for (const g of games) {
    const site = path.join(work, g); fs.mkdirSync(site);
    fs.copyFileSync(path.join(ROOT, 'web/index.html'), path.join(site, 'index.html'));
    fs.copyFileSync(engine, path.join(site, 'hopla.js'));
    fs.copyFileSync(font, path.join(site, 'font-data.js'));
    fs.writeFileSync(path.join(site, 'game-data.js'), pack(path.join(ROOT, 'games', g)));
    const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
    const bad = [];
    p.on('pageerror', e => bad.push('ページのエラー: ' + e.message));
    p.on('console', m => {
      const t = m.text();
      if (/stack traceback|^\S+\.lua:\d+:/.test(t)) bad.push('Lua: ' + t.split('\n')[0]);
      else if (/^WebGL: /.test(t)) bad.push(t);
    });
    try {
      await p.goto('file://' + path.join(site, 'index.html'));
      await p.waitForSelector('#start', { state: 'visible', timeout: 60000 });
      await p.click('#start');
      await p.waitForTimeout(4000);                       // 起動画面のあと、タイトルまで
      for (const k of ['Enter', 'Space', 'z']) { await p.keyboard.down(k); await p.waitForTimeout(100); await p.keyboard.up(k); await p.waitForTimeout(600); }
      await p.mouse.click(640, 400); await p.waitForTimeout(300);
      await p.keyboard.down('ArrowRight'); await p.waitForTimeout(1200); await p.keyboard.up('ArrowRight');
      await p.waitForTimeout(800);
      if (shots) await p.screenshot({ path: path.join(shots, g + '.png') });
    } catch (e) { bad.push('動かせなかった: ' + e.message.split('\n')[0]); }
    await p.close();
    const uniq = [...new Set(bad)];
    if (uniq.length) failures++;
    console.log(`${uniq.length ? 'NG' : 'OK'} ${g}` + uniq.slice(0, 4).map(s => '\n   ' + s).join(''));
  }
  await b.close();
  fs.rmSync(work, { recursive: true, force: true });
  console.log(`${failures} failure(s)`);
  process.exit(failures ? 1 : 0);
})();
