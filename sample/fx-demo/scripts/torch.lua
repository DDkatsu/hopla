-- たいまつ: 火を出し続ける (光の半径はインスペクターで 180 にしてある)

function start()
  self.light_flicker = true
  emitter({ x = self.x + self.w / 2, y = self.y }, "fire", 30)
end
