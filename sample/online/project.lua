-- Hopla project
return {
  title = "Online Demo",
  width = 1280,
  height = 720,
  background = "#EAF7FB",
  start = "main",
  touch_pad = "auto",
  -- 中継サーバーのアドレス。自分のパソコンで node server/relay.js を動かしたときは このまま
  -- Cloudflare などに置いたら "wss://〜" に書きかえる
  online_server = "ws://localhost:8787",
}
