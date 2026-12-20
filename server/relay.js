// Hopla のオンライン対戦用 中継サーバー (Node.js 18 以上。ほかに入れる物はありません)
//   起動: node relay.js          (ポートを変える時: PORT=9000 node relay.js)
//   ゲームからは ws://このPCのアドレス:8787 につなぐ (同じ Wi-Fi の中で遊ぶ時)
// やっていること: 同じ「部屋」に入った人どうしで、送られた物をそのまま配るだけ (ゲームの中身は見ない)
"use strict";
const http = require("http");
const crypto = require("crypto");

const PORT = Number(process.env.PORT || 8787);
const MAX_ROOM = Number(process.env.MAX_ROOM || 16);   // 1つの部屋に入れる人数
const MAX_MSG = 64 * 1024;                              // 1回に送れる大きさ
const GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";

const rooms = new Map();   // "ゲーム名/部屋名" → { next: 1, members: Map(id → client) }

function frame(text) {
  const data = Buffer.from(text, "utf8");
  const n = data.length;
  let head;
  if (n < 126) head = Buffer.from([0x81, n]);
  else if (n < 65536) { head = Buffer.alloc(4); head[0] = 0x81; head[1] = 126; head.writeUInt16BE(n, 2); }
  else { head = Buffer.alloc(10); head[0] = 0x81; head[1] = 127; head.writeBigUInt64BE(BigInt(n), 2); }
  return Buffer.concat([head, data]);
}

function send(c, obj) { if (!c.closed) c.sock.write(frame(JSON.stringify(obj))); }

function leave(c) {
  if (c.closed) return;
  c.closed = true;
  const r = c.room && rooms.get(c.room);
  if (!r) return;
  r.members.delete(c.id);
  for (const o of r.members.values()) send(o, { t: "leave", id: c.id });
  if (r.members.size === 0) rooms.delete(c.room);
}

function onMessage(c, text) {
  let m;
  try { m = JSON.parse(text); } catch (e) { return; }
  if (!m || typeof m !== "object") return;
  if (m.t === "join" && !c.room) {
    const game = String(m.game || "game").slice(0, 80), name = String(m.room || "lobby").slice(0, 80);
    const key = game + "/" + name;
    let r = rooms.get(key);
    if (!r) { r = { next: 1, members: new Map() }; rooms.set(key, r); }
    if (r.members.size >= MAX_ROOM) { send(c, { t: "full" }); return; }
    c.room = key; c.id = r.next++;
    const peers = [...r.members.keys()];
    r.members.set(c.id, c);
    send(c, { t: "welcome", id: c.id, peers });
    for (const o of r.members.values()) if (o !== c) send(o, { t: "join", id: c.id });
  } else if (m.t === "send" && c.room) {
    const r = rooms.get(c.room);
    if (!r) return;
    const out = JSON.stringify({ t: "msg", from: c.id, d: m.d });
    for (const o of r.members.values()) {
      if (o === c) continue;
      if (m.to != null && o.id !== m.to) continue;
      if (!o.closed) o.sock.write(frame(out));
    }
  }
}

const server = http.createServer((req, res) => {
  res.writeHead(200, { "content-type": "text/plain; charset=utf-8" });
  res.end("Hopla relay OK\n");
});

server.on("upgrade", (req, sock) => {
  const key = req.headers["sec-websocket-key"];
  if (!key || (req.headers.upgrade || "").toLowerCase() !== "websocket") { sock.destroy(); return; }
  const accept = crypto.createHash("sha1").update(key + GUID).digest("base64");
  sock.write("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + accept + "\r\n\r\n");
  sock.setNoDelay(true);
  const c = { sock, room: null, id: 0, closed: false };
  let buf = Buffer.alloc(0), parts = [];
  sock.on("data", (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    for (;;) {
      if (buf.length < 2) return;
      const fin = buf[0] & 0x80, op = buf[0] & 0x0f, masked = buf[1] & 0x80;
      let len = buf[1] & 0x7f, pos = 2;
      if (len === 126) { if (buf.length < 4) return; len = buf.readUInt16BE(2); pos = 4; }
      else if (len === 127) { if (buf.length < 10) return; len = Number(buf.readBigUInt64BE(2)); pos = 10; }
      if (len > MAX_MSG) { sock.destroy(); return; }
      const mpos = pos; if (masked) pos += 4;
      if (buf.length < pos + len) return;
      const data = Buffer.from(buf.subarray(pos, pos + len));
      if (masked) for (let i = 0; i < len; i++) data[i] ^= buf[mpos + (i & 3)];
      buf = buf.subarray(pos + len);
      if (op === 0x8) { leave(c); sock.end(Buffer.from([0x88, 0])); return; }
      if (op === 0x9) { sock.write(Buffer.concat([Buffer.from([0x8a, data.length]), data])); continue; }
      if (op === 0x1 || op === 0x0) {
        parts.push(data);
        if (fin) { const t = Buffer.concat(parts).toString("utf8"); parts = []; onMessage(c, t); }
      }
    }
  });
  sock.on("close", () => leave(c));
  sock.on("error", () => leave(c));
});

server.listen(PORT, () => console.log("Hopla relay: ws://localhost:" + PORT + "  (Ctrl+C で止めます)"));
