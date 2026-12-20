// Hopla のオンライン対戦用 中継サーバー (Cloudflare 版)。中身は ../relay.js と同じ約束で動く
//   ゲーム → { t: "join", game, room } / { t: "send", d, to }
//   サーバー → { t: "welcome", id, peers } / { t: "join", id } / { t: "leave", id } / { t: "msg", from, d } / { t: "full" }
// 1つの部屋 (ゲーム名/部屋名) を 1つの Durable Object が受け持つ
const MAX_ROOM = 16;
const MAX_MSG = 64 * 1024;

export default {
  async fetch(req, env) {
    if (req.headers.get("Upgrade") !== "websocket") return new Response("Hopla relay OK\n");
    const url = new URL(req.url);
    // 部屋はつないだ後の join で決まるので、ここでは ?room=ゲーム名/部屋名 (無ければ lobby) で振り分ける
    const key = (url.searchParams.get("room") || "lobby").slice(0, 160);
    const stub = env.ROOMS.get(env.ROOMS.idFromName(key));
    return stub.fetch(req);
  },
};

export class Room {
  constructor(state) { this.state = state; }

  others(ws) { return this.state.getWebSockets().filter((o) => o !== ws && o.deserializeAttachment()?.id); }

  async fetch() {
    const pair = new WebSocketPair();
    this.state.acceptWebSocket(pair[1]);
    pair[1].serializeAttachment({ id: 0 });
    return new Response(null, { status: 101, webSocket: pair[0] });
  }

  async webSocketMessage(ws, text) {
    if (typeof text !== "string" || text.length > MAX_MSG) return;
    let m;
    try { m = JSON.parse(text); } catch (e) { return; }
    const me = ws.deserializeAttachment() || { id: 0 };
    if (m.t === "join" && !me.id) {
      const peers = this.others(ws).map((o) => o.deserializeAttachment().id);
      if (peers.length >= MAX_ROOM) { ws.send(JSON.stringify({ t: "full" })); return; }
      const next = ((await this.state.storage.get("next")) || 1);
      await this.state.storage.put("next", next + 1);
      ws.serializeAttachment({ id: next });
      ws.send(JSON.stringify({ t: "welcome", id: next, peers }));
      for (const o of this.others(ws)) o.send(JSON.stringify({ t: "join", id: next }));
    } else if (m.t === "send" && me.id) {
      const out = JSON.stringify({ t: "msg", from: me.id, d: m.d });
      for (const o of this.others(ws)) {
        if (m.to != null && o.deserializeAttachment().id !== m.to) continue;
        try { o.send(out); } catch (e) {}
      }
    }
  }

  async webSocketClose(ws) { this.leave(ws); }
  async webSocketError(ws) { this.leave(ws); }

  leave(ws) {
    const me = ws.deserializeAttachment() || {};
    if (!me.id) return;
    ws.serializeAttachment({ id: 0 });
    for (const o of this.others(ws)) { try { o.send(JSON.stringify({ t: "leave", id: me.id })); } catch (e) {} }
    try { ws.close(1000, "bye"); } catch (e) {}
  }
}
