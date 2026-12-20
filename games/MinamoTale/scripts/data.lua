-- ミナモ村ものがたり のデータ (タイル・人・てき・道具・お店)
local D = {}

D.TILE = 48

-- 地図の記号 → tiles.png のコマ番号 / 通れないか / てきが出るか
D.TILES = {
  ["."] = { frame = 1 },  [","] = { frame = 2, encounter = true }, ["T"] = { frame = 3, solid = true },
  ["~"] = { frame = 4, solid = true }, [":"] = { frame = 5 }, ["W"] = { frame = 6, solid = true },
  ["R"] = { frame = 7, solid = true }, ["D"] = { frame = 8, solid = true }, ["f"] = { frame = 9 },
  ["="] = { frame = 10 }, ["#"] = { frame = 11, solid = true }, ["_"] = { frame = 12, encounter = true },
  ["C"] = { frame = 13 }, ["S"] = { frame = 14 }, ["F"] = { frame = 15, solid = true },
  ["O"] = { frame = 16, solid = true }, ["s"] = { frame = 17, solid = true }, ["X"] = { frame = 18, solid = true },
  ["K"] = { frame = 19, solid = true, counter = true }, ["w"] = { frame = 20 }, ["E"] = { frame = 5 },
  ["B"] = { frame = 12 },
}

-- 地図の出入り口: その記号を踏むと別の地図へ
D.WARPS = {
  village = { { at = "E", to = "field", x = 2, y = 12, dir = "right" } },
  field = { { at = "E", to = "village", x = 30, y = 9, dir = "left" }, { at = "C", to = "cave", x = 17, y = 22, dir = "up" } },
  cave = { { at = "S", to = "field", x = 40, y = 5, dir = "down" } },
}

D.MAP_INFO = {
  village = { name = "ミナモ村", music = "sounds/town.ogg", rate = 0 },
  field = { name = "ひろい草原", music = "sounds/field.ogg", rate = 14, enemies = { "acorn", "acorn", "crow" } },
  cave = { name = "こだまの洞くつ", music = "sounds/cave.ogg", rate = 12, enemies = { "rock", "shadow", "crow", "shadow" } },
}

-- 人: sprite は npcs.png の何人目か (1 から)。talk は話す言葉 (ページの一覧)。flag で話が変わる
D.NPCS = {
  village = {
    { id = "elder", name = "長老ハク", x = 15, y = 7, sprite = 1, talk = function(f)
      if f.boss then return { "長老ハク「泉に水がもどってきた…!", "ありがとう、ルカ。おまえは村のほこりじゃ。" } end
      if not f.quest then
        f.quest = true
        return { "長老ハク「ルカ、よく来てくれた。", "村の泉が、日に日に かれていくのじゃ。",
                 "東の草原をこえた先の『こだまの洞くつ』で", "『ねじれ大樹』という木のばけものが 目をさました。",
                 "あやつが 地下の水を 吸いあげておる。", "どうか、たおしてきてくれんか。",
                 "橋の門番には わしから話を通しておいた。", "準備は 道具屋と武器屋でととのえるのじゃぞ。" }
      end
      return { "長老ハク「洞くつは 草原の北東じゃ。", "つかれたら 宿屋のミナで休むがよい。" }
    end },
    { id = "inn", name = "宿屋ミナ", x = 25, y = 7, sprite = 3, inn = true },
    { id = "item", name = "道具屋ポポ", x = 6, y = 14, sprite = 2, shop = "items" },
    { id = "arms", name = "武器屋ガンツ", x = 26, y = 14, sprite = 7, shop = "arms" },
    { id = "kid", name = "子どものテト", x = 10, y = 12, sprite = 4, walk = true, talk = function(f)
      if f.boss then return { "テト「ルカにいちゃん すごい!", "おおきくなったら ぼくも ぼうけんする!" } end
      return { "テト「背の高い草むらには まものがいるんだって。", "道の上なら でてこないよ!" }
    end },
    { id = "woman", name = "村のサラ", x = 21, y = 12, sprite = 6, walk = true, talk = function(f)
      if f.boss then return { "サラ「井戸の水が きれいになったわ!", "今夜は お祝いね。" } end
      return { "サラ「どうぐの『やくそう』は たたかいの中でも 使えるわ。", "Xキーで いつでも メニューを開けるのよ。" }
    end },
    { id = "sign", name = "立て札", x = 30, y = 8, sign = true, talk = function(f)
      return { "『東 → ひろい草原 / こだまの洞くつ』" }
    end },
  },
  field = {
    { id = "guard", name = "門番ロウ", x = 20, y = 12, sprite = 5, blocker = true, talk = function(f)
      if not f.quest then return { "門番ロウ「この先は まものが多い。", "長老の許しがなければ 通せないな。" } end
      if not f.guard_ok then
        f.guard_ok = true
        return { "門番ロウ「長老から 話は聞いている。", "気をつけてな、ルカ。道をあけよう。" }
      end
      return { "門番ロウ「むりはするなよ。" }
    end },
    { id = "sign2", name = "立て札", x = 5, y = 11, sign = true, talk = function(f)
      return { "『西 → ミナモ村 / 北東 → こだまの洞くつ』" }
    end },
  },
  cave = {
    { id = "boss", name = "ねじれ大樹", x = 15, y = 2, boss = true },
  },
}

-- てき。img は images の中の絵
D.ENEMIES = {
  acorn = { name = "どんぐりん", img = "images/e_acorn.png", hp = 14, atk = 8, def = 2, agi = 4, exp = 4, gold = 4 },
  crow = { name = "ほねがらす", img = "images/e_crow.png", hp = 20, atk = 11, def = 3, agi = 9, exp = 7, gold = 6 },
  rock = { name = "いしころん", img = "images/e_rock.png", hp = 36, atk = 15, def = 12, agi = 2, exp = 14, gold = 12 },
  shadow = { name = "かげぼうし", img = "images/e_shadow.png", hp = 30, atk = 17, def = 5, agi = 8, exp = 16, gold = 14, curse = true },
  boss = { name = "ねじれ大樹", img = "images/e_boss.png", hp = 220, atk = 26, def = 10, agi = 5, exp = 0, gold = 0, boss = true, size = 4 },
}

D.ITEMS = {
  herb = { name = "やくそう", price = 8, desc = "HPを 35 回復", heal = 35 },
  water = { name = "せいすい", price = 20, desc = "MPを 15 回復", mp = 15 },
  big = { name = "ミナモの実", price = 45, desc = "HPを 100 回復", heal = 100 },
}
D.ITEM_ORDER = { "herb", "water", "big" }

D.WEAPONS = {
  { name = "木のつるぎ", atk = 2, price = 0 },
  { name = "どうのつるぎ", atk = 7, price = 60 },
  { name = "はがねのつるぎ", atk = 14, price = 200 },
}
D.ARMORS = {
  { name = "ぬののふく", def = 1, price = 0 },
  { name = "かわのよろい", def = 5, price = 50 },
  { name = "くさりかたびら", def = 11, price = 170 },
}

D.SHOPS = {
  items = { { "item", "herb" }, { "item", "water" }, { "item", "big" } },
  arms = { { "weapon", 2 }, { "weapon", 3 }, { "armor", 2 }, { "armor", 3 } },
}

-- わざ (lv で覚える)
D.SKILLS = {
  { name = "ひのこ", mp = 3, lv = 1, kind = "fire", power = 16, desc = "てき1体に 火のダメージ" },
  { name = "いやし", mp = 4, lv = 2, kind = "heal", power = 40, desc = "HPを 回復" },
  { name = "ほのおのうず", mp = 7, lv = 5, kind = "fireall", power = 20, desc = "てき全部に 火のダメージ" },
  { name = "みなもの祈り", mp = 9, lv = 8, kind = "heal", power = 120, desc = "HPを 大きく回復" },
}

-- レベルアップに いる経験値 (合計)
function D.exp_for(lv) return math.floor(10 * (lv - 1) ^ 1.8 + 0.5) end

function D.new_game()
  return {
    map = "village", x = 15, y = 10, dir = "up",
    lv = 1, exp = 0, gold = 30,
    hp = 32, mhp = 32, mp = 8, mmp = 8, str = 8, vit = 4, agi = 6,
    weapon = 1, armor = 1,
    items = { herb = 2, water = 0, big = 0 },
    flags = {}, steps = 0,
  }
end

return D
