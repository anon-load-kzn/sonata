-- SONATA — a rhythm game with classical music
-- Lanes: S D K L, or A S D J K L in Extreme (by physical position, so they work on any keyboard layout).
-- Gamepad: Left, Down, A, B (Extreme: Left, Down, Right, X, A, B).   Esc: pause / back.   Tab: language.   F11: fullscreen.
local piano = require("piano")
local scene = require("scene")
local lang = require("lang")
local midi = require("midi")

local lg = love.graphics
local W, H = 455, 256                 -- "hi-bit" resolution, scaled x3 to 1365x768
local HIT_Y = 222                     -- the line where notes must be hit
local LANE_W = 30
local LANES, LANE_X0 = 4, 0           -- set by setLayout(): 4 lanes, or 6 in Extreme
local INTRO = 3.0                     -- countdown seconds before the first note

-- {window in seconds, points, accuracy value}
local JUDGEMENTS = { { 0.050, 100, 1.0 }, { 0.100, 70, 0.7 }, { 0.150, 40, 0.4 } }
local MAX_WINDOW = JUDGEMENTS[#JUDGEMENTS][1]

local DIFFICULTIES = {
  { gap = 0.95, speed = 85, penalty = 0.035, canLose = false },
  { gap = 0.48, speed = 110, penalty = 0.06, canLose = true },
  { gap = 0.30, speed = 140, penalty = 0.08, canLose = true },
  { gap = 0.21, speed = 170, penalty = 0.09, canLose = true, lanes = 6 },   -- Extreme
}
local DIFF_COLORS = { { 0.71, 0.55, 1.00 }, { 1.00, 0.82, 0.37 }, { 1.00, 0.50, 0.66 }, { 1.00, 0.30, 0.25 } }

-- Each layout: lane colours, physical key positions (scancodes) and gamepad buttons
local LAYOUTS = {
  [4] = {
    colors = { { 0.37, 0.83, 1.00 }, { 0.71, 0.55, 1.00 }, { 1.00, 0.82, 0.37 }, { 1.00, 0.50, 0.66 } },
    scancodes = { "s", "d", "k", "l" },
    buttons = { "dpleft", "dpdown", "a", "b" },
  },
  [6] = {
    colors = { { 0.37, 0.83, 1.00 }, { 0.45, 0.62, 1.00 }, { 0.71, 0.55, 1.00 },
               { 1.00, 0.82, 0.37 }, { 1.00, 0.62, 0.40 }, { 1.00, 0.50, 0.66 } },
    scancodes = { "a", "s", "d", "j", "k", "l" },
    buttons = { "dpleft", "dpdown", "dpright", "x", "a", "b" },
  },
}
local laneColors, laneLabels, SCANCODE_LANE, BUTTON_LANE

local function setLayout(n)
  local L = LAYOUTS[n]
  LANES, laneColors, laneLabels = n, L.colors, L.labels or L.scancodes
  LANE_X0 = math.floor(W / 2 - n / 2 * LANE_W)
  SCANCODE_LANE, BUTTON_LANE = {}, {}
  for i = 1, n do
    SCANCODE_LANE[L.scancodes[i]] = i
    BUTTON_LANE[L.buttons[i]] = i
  end
end

local state = "loading"
local canvas, fontSmall, fontMedium, fontBig
local songs, bests = {}, {}
local songIndex, difficulty = 1, 1
local game, result
local clock = 0                       -- total running time (animates the background)
local TEST = os.getenv("SONATA_TEST") -- test mode: plays by itself and saves screenshots
if TEST then
  -- print errors to the terminal and quit, instead of showing the error screen
  function love.errorhandler(msg)
    print("ERROR: " .. tostring(msg))
    print(debug.traceback())
  end
end

---------------------------------------------------------------- crisp text layer
-- The landscape and the shapes are pixel art drawn at 455x256 and scaled up, but text is
-- queued here and drawn afterwards at the real screen resolution, so it is always sharp
-- (important for Cyrillic, which is unreadable at tiny pixel sizes).
local FONT_FILE = "fonts/DejaVuSans.ttf"
local UI_SIZES = { small = 8, medium = 15, big = 30 }
local uiScale, uiFonts = 0, {}
local textQueue = {}
local currentFont

local function uiFontProxy(key)          -- measures in canvas units, like a normal font
  return {
    key = key,
    getWidth = function(self, t) return uiFonts[self.key]:getWidth(t) / uiScale end,
    getHeight = function(self) return uiFonts[self.key]:getHeight() / uiScale end,
  }
end

local function updateUIScale(s)
  if s == uiScale then return end
  uiScale = s
  for key, size in pairs(UI_SIZES) do uiFonts[key] = lg.newFont(FONT_FILE, size * s, "normal") end
end

local function setUIFont(f) currentFont = f end

local function uiPrint(text, x, y)
  local r, g, b, a = lg.getColor()
  local sx, sy, sw, sh = lg.getScissor()
  textQueue[#textQueue + 1] = { text, x, y, currentFont.key, r, g, b, a, sx, sy, sw, sh }
end

local function flushText(ox, oy, s)
  for _, e in ipairs(textQueue) do
    lg.setFont(uiFonts[e[4]])
    if e[9] then lg.setScissor(ox + e[9] * s, oy + e[10] * s, e[11] * s, e[12] * s) else lg.setScissor() end
    lg.setColor(e[5], e[6], e[7], e[8])
    lg.print(e[1], math.floor(ox + e[2] * s + 0.5), math.floor(oy + e[3] * s + 0.5))
  end
  lg.setScissor()
  textQueue = {}
end

---------------------------------------------------------------- helpers
local function T() return lang.t() end

local function centered(text, y, font, color)
  setUIFont(font)
  local x = math.floor((W - font:getWidth(text)) / 2)
  lg.setColor(0, 0, 0, 0.6)
  uiPrint(text, x + 1, y + 1)
  lg.setColor(color or { 1, 1, 1 })
  uiPrint(text, x, y)
end

-- Show the real key names of the user's keyboard layout (on AZERTY, Dvorak... the letters differ)
local function updateLaneLabels()
  for _, L in pairs(LAYOUTS) do
    L.labels = {}
    for i, sc in ipairs(L.scancodes) do
      local key = love.keyboard.getKeyFromScancode(sc)
      L.labels[i] = (key and key ~= "unknown" and key ~= "") and key:upper() or sc:upper()
    end
  end
  setLayout(LANES)
end

local function layoutFor(d) return DIFFICULTIES[d].lanes or 4 end

local function bestKey() return songs[songIndex].file .. ":" .. difficulty end

local function loadSettings()
  if love.filesystem.getInfo("bests.txt") then
    for line in love.filesystem.lines("bests.txt") do
      local k, v = line:match("^(.-)=(%d+)$")
      if k then bests[k] = tonumber(v) end
    end
  end
  local saved = love.filesystem.read("language.txt")
  if saved and lang.text[saved] then lang.current = saved end
end

local function saveBests()
  local t = {}
  for k, v in pairs(bests) do t[#t + 1] = k .. "=" .. v end
  love.filesystem.write("bests.txt", table.concat(t, "\n"))
end

-- "moonlight-sonata.mid" -> "Moonlight Sonata" (used when a song has no .txt description)
local function prettyName(file)
  local name = file:gsub("%.[mM][iI][dD][iI]?$", ""):gsub("[_%-]+", " ")
  return (name:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

-- Songs are plain MIDI files. They are read from the game's "songs" folder and from the
-- player's own folder (~/.local/share/love/sonata/songs): drop any .mid there and it shows up.
local function loadSongs()
  love.filesystem.createDirectory("songs")
  for _, f in ipairs(love.filesystem.getDirectoryItems("songs")) do
    if f:lower():match("%.midi?$") then
      local data = love.filesystem.read("songs/" .. f)
      local ok, notes = pcall(midi.read, data or "")
      if ok and notes and #notes > 0 then
        local info = midi.readInfo(love.filesystem.read("songs/" .. f:gsub("%.[^.]+$", ".txt")))
        local speed = tonumber(info.speed) or 1
        if speed ~= 1 then
          for _, n in ipairs(notes) do n[1], n[3] = n[1] / speed, n[3] / speed end
        end
        local name = prettyName(f)
        songs[#songs + 1] = {
          file = f, notes = notes,
          title = { en = info.title_en or name, ru = info.title_ru or info.title_en or name },
          composer = { en = info.composer_en or "", ru = info.composer_ru or info.composer_en or "" },
          credit = info.credit or "",
          instrument = info.instrument or "piano",
          melodyTrack = tonumber(info.melody_track),
        }
      else
        print("Could not read " .. f .. ": " .. tostring(notes))
      end
    end
  end
  table.sort(songs, function(a, b) return lang.pick(a.title) < lang.pick(b.title) end)
end

---------------------------------------------------------------- chart
-- The hand carrying the melody is the track with the highest average pitch
local DRUM_CHANNEL = 9                  -- "channel 10" in General MIDI: percussion

local function melodyTrack(song)
  if song.melodyTrack then return song.melodyTrack end
  local sum, count = {}, {}
  for _, n in ipairs(song.notes) do
    if n[6] ~= DRUM_CHANNEL then
      sum[n[5]] = (sum[n[5]] or 0) + n[2]
      count[n[5]] = (count[n[5]] or 0) + 1
    end
  end
  local best, avg = nil, -1
  for track, s in pairs(sum) do
    if s / count[track] > avg then best, avg = track, s / count[track] end
  end
  return best
end

-- Choose which notes the player must hit (depending on difficulty) and in which lane.
-- Lanes follow the melody: if the pitch goes up the lane moves right, if it goes down, left.
local function buildChart(song, diff)
  local mel = melodyTrack(song)
  local groups = {}
  for i, n in ipairs(song.notes) do
    if n[5] == mel and n[6] ~= DRUM_CHANNEL then
      local g = groups[#groups]
      if g and n[1] - g.t < 0.03 then g[#g + 1] = i else groups[#groups + 1] = { t = n[1], i } end
    end
  end
  local chart, playable = {}, {}
  local lanes = diff.lanes or 4
  local lastT, lastPitch, lane = -99, nil, math.floor(lanes / 2)
  for _, g in ipairs(groups) do
    local top = g[1]
    for k = 2, #g do
      if song.notes[g[k]][2] > song.notes[top][2] then top = g[k] end
    end
    local n = song.notes[top]
    local melodic = n[3] >= 0.45 or #g >= 2
    local gap = g.t - lastT
    if gap >= diff.gap or (melodic and gap >= diff.gap * 0.5) then
      if lastPitch then
        local d = n[2] - lastPitch
        local step = math.abs(d) >= 5 and 2 or 1
        if lanes > 4 and math.abs(d) >= 9 then step = 3 end
        if d > 0 then lane = lane + step elseif d < 0 then lane = lane - step end
        if lane > lanes then lane = lanes - 1 elseif lane < 1 then lane = 2 end
      end
      chart[#chart + 1] = { t = g.t, lane = lane, note = top }
      playable[top] = true
      lastT, lastPitch = g.t, n[2]
    end
  end
  return chart, playable
end

---------------------------------------------------------------- gameplay
local function startGame()
  local song, diff = songs[songIndex], DIFFICULTIES[difficulty]
  setLayout(layoutFor(difficulty))
  local chart, playable = buildChart(song, diff)
  local finish = 0
  for _, n in ipairs(song.notes) do finish = math.max(finish, n[1] + math.min(n[3], 2)) end
  -- dense orchestral scores (many notes per second) get a softer accompaniment so it does not saturate
  local pitched = 0
  for _, n in ipairs(song.notes) do
    if n[6] ~= DRUM_CHANNEL then pitched = pitched + 1 end
  end
  local density = pitched / math.max(1, finish)
  local accVolume = 0.45 * math.min(1, math.sqrt(6 / density))
  game = {
    song = song, diff = diff, chart = chart, playable = playable, accVolume = accVolume,
    t = -INTRO, autoIdx = 1, judgeIdx = 1, drawIdx = 1, finish = finish + 2,
    score = 0, combo = 0, maxCombo = 0, crowd = 0.5,
    counts = { 0, 0, 0, 0 },            -- perfect, good, ok, miss
    popups = {}, sparks = {},
    held = {}, glow = {},
  }
  for l = 1, LANES do game.held[l], game.glow[l] = false, 0 end
  piano.silence()
  state = "playing"
  if TEST then
    print(("chart %s: %d notes to play in %.0f s (%.1f per second)"):format(song.file, #chart, finish,
      #chart / math.max(1, finish)))
  end
end

local function finishGame(lost)
  local g = game
  local total = g.counts[1] + g.counts[2] + g.counts[3] + g.counts[4]   -- notes already passed
  local sum = 0
  for k = 1, 3 do sum = sum + g.counts[k] * JUDGEMENTS[k][3] end
  local accuracy = total > 0 and sum / total or 0
  local grade = accuracy >= 0.95 and "S" or accuracy >= 0.85 and "A" or accuracy >= 0.70 and "B"
      or accuracy >= 0.50 and "C" or "D"
  if lost then grade = "-" end
  local k = bestKey()
  local newBest = not lost and not TEST and g.score > (bests[k] or 0)
  if newBest then
    bests[k] = g.score
    saveBests()
  end
  result = { score = g.score, accuracy = accuracy, grade = grade, maxCombo = g.maxCombo,
    counts = g.counts, newBest = newBest, lost = lost }
  if lost then piano.miss() end
  state = "result"
end

local function multiplier(combo) return math.min(4, 1 + math.floor(combo / 10)) end

local function popup(kind, color)
  game.popups = { { kind = kind, color = color, life = 0.6 } }
end

local function spawnSparks(lane, judgement)
  local x = LANE_X0 + (lane - 0.5) * LANE_W
  for _ = 1, 14 - judgement * 3 do
    game.sparks[#game.sparks + 1] = {
      x = x, y = HIT_Y, vx = love.math.random(-60, 60), vy = love.math.random(-110, -30),
      life = 0.4 + love.math.random() * 0.3, color = laneColors[lane],
    }
  end
end

local function miss(note)
  local g = game
  note.judged = "miss"
  g.counts[4] = g.counts[4] + 1
  g.combo = 0
  g.crowd = math.max(0, g.crowd - g.diff.penalty)
  popup("miss", { 0.6, 0.6, 0.7 })
  piano.miss()
  if g.crowd <= 0 and g.diff.canLose then finishGame(true) end
end

local function press(lane)
  local g = game
  g.held[lane] = true
  g.glow[lane] = 1
  local target
  for k = g.judgeIdx, #g.chart do
    local c = g.chart[k]
    if c.t > g.t + MAX_WINDOW then break end
    if not c.judged and c.lane == lane and math.abs(c.t - g.t) <= MAX_WINDOW then
      target = c
      break
    end
  end
  if not target then                    -- pressed with no note: tiny penalty
    g.crowd = math.max(0, g.crowd - 0.01)
    return
  end
  local d = math.abs(target.t - g.t)
  for idx, j in ipairs(JUDGEMENTS) do
    if d <= j[1] then
      target.judged = idx
      g.counts[idx] = g.counts[idx] + 1
      g.combo = g.combo + 1
      g.maxCombo = math.max(g.maxCombo, g.combo)
      g.score = g.score + j[2] * multiplier(g.combo)
      g.crowd = math.min(1, g.crowd + 0.02)
      piano.play(g.song.notes[target.note][2], 0.85, g.song.instrument)
      popup(idx, laneColors[lane])
      spawnSparks(lane, idx)
      return
    end
  end
end

local function updateGame(dt)
  local g = game
  g.t = g.t + dt
  local notes = g.song.notes

  -- automatic accompaniment: everything the player does not play
  while g.autoIdx <= #notes and notes[g.autoIdx][1] <= g.t do
    local n = notes[g.autoIdx]
    if n[6] == DRUM_CHANNEL then
      piano.drum(n[2], 0.55 * n[4])
    elseif not g.playable[g.autoIdx] then
      piano.play(n[2], g.accVolume * n[4], g.song.instrument)
    end
    g.autoIdx = g.autoIdx + 1
  end

  -- notes that went past without being hit
  while g.judgeIdx <= #g.chart do
    local c = g.chart[g.judgeIdx]
    if c.judged then
      g.judgeIdx = g.judgeIdx + 1
    elseif g.t > c.t + MAX_WINDOW then
      miss(c)
      if state ~= "playing" then return end
      g.judgeIdx = g.judgeIdx + 1
    else
      break
    end
  end

  for l = 1, LANES do g.glow[l] = math.max(0, g.glow[l] - dt * 4) end
  for i = #g.popups, 1, -1 do
    local p = g.popups[i]
    p.life = p.life - dt
    if p.life <= 0 then table.remove(g.popups, i) end
  end
  for i = #g.sparks, 1, -1 do
    local s = g.sparks[i]
    s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
    s.vy = s.vy + 300 * dt
    s.life = s.life - dt
    if s.life <= 0 then table.remove(g.sparks, i) end
  end

  if g.t > g.finish then finishGame(false) end
end

---------------------------------------------------------------- drawing
-- Modern "metal + glass" look, translated to pixel art --------------------------
local STEEL = { 0.72, 0.77, 0.88 }

local function mix(c, k, a) return { c[1] + (k[1] - c[1]) * a, c[2] + (k[2] - c[2]) * a, c[3] + (k[3] - c[3]) * a } end
local function shade(c, f) return { c[1] * f, c[2] * f, c[3] * f } end
local WHITE = { 1, 1, 1 }

-- Frosted glass panel: translucent body, diagonal sheen, bright 1px rim, top highlight
local function glassPanel(x, y, w, h, alpha)
  alpha = alpha or 1
  lg.setColor(0.04, 0.03, 0.10, 0.55 * alpha)
  lg.rectangle("fill", x, y, w, h, 4)
  lg.setColor(0.60, 0.66, 0.90, 0.10 * alpha)
  lg.rectangle("fill", x, y, w, h, 4)
  lg.setScissor(x, y, w, h)
  lg.setColor(1, 1, 1, 0.05 * alpha)
  for i = 0, 2 do
    local bx = x + 12 + i * 16
    lg.polygon("fill", bx, y, bx + 8 - i * 2, y, bx + 8 - i * 2 - h * 0.7, y + h, bx - h * 0.7, y + h)
  end
  lg.setScissor()
  lg.setColor(STEEL[1], STEEL[2], STEEL[3], 0.45 * alpha)
  lg.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 4)
  lg.setColor(1, 1, 1, 0.45 * alpha)
  lg.rectangle("fill", x + 4, y + 1, w - 8, 1)
end

-- Chrome text: steel base, bright upper half, dark "horizon" line in the middle
local function chromeText(text, y, font)
  setUIFont(font)
  local x = math.floor((W - font:getWidth(text)) / 2)
  local h = font:getHeight()
  lg.setColor(0, 0, 0, 0.7)
  uiPrint(text, x + 1, y + 2)
  lg.setColor(0.55, 0.6, 0.72)
  uiPrint(text, x, y)
  lg.setScissor(0, y, W, math.floor(h * 0.52))
  lg.setColor(0.96, 0.97, 1)
  uiPrint(text, x, y)
  lg.setScissor(0, y + math.floor(h * 0.52), W, 1)
  lg.setColor(0.35, 0.38, 0.5)
  uiPrint(text, x, y)
  lg.setScissor()
end

-- Metallic gem: dark outline, bevelled body (light top, colour middle, dark bottom), specular glint
local function drawGem(lane, y, grey)
  local c = grey and { 0.42, 0.42, 0.48 } or laneColors[lane]
  local x = LANE_X0 + (lane - 1) * LANE_W + 4
  y = math.floor(y)
  local o = shade(c, 0.25)
  lg.setColor(o[1], o[2], o[3], 1)
  lg.rectangle("fill", x, y - 5, 22, 11, 3)
  local top = mix(c, WHITE, 0.55)
  lg.setColor(top)
  lg.rectangle("fill", x + 1, y - 4, 20, 3, 2)
  lg.setColor(c)
  lg.rectangle("fill", x + 1, y - 2, 20, 4)
  local bottom = shade(c, 0.55)
  lg.setColor(bottom)
  lg.rectangle("fill", x + 1, y + 2, 20, 3, 2)
  lg.setColor(1, 1, 1, grey and 0.25 or 0.95)
  lg.rectangle("fill", x + 3, y - 4, 8, 1)
  lg.rectangle("fill", x + 17, y - 3, 1, 1)
end

local function drawGame()
  local g = game
  local tr = T()
  scene.draw(clock)

  -- the note highway
  glassPanel(LANE_X0 - 4, -4, LANE_W * LANES + 8, H + 8)
  for l = 1, LANES do
    if g.glow[l] > 0 then
      local col = laneColors[l]
      lg.setColor(col[1], col[2], col[3], g.glow[l] * 0.18)
      lg.rectangle("fill", LANE_X0 + (l - 1) * LANE_W, 0, LANE_W, HIT_Y)
    end
  end
  lg.setColor(1, 1, 1, 0.08)
  for l = 1, LANES - 1 do lg.rectangle("fill", LANE_X0 + l * LANE_W, 0, 1, H) end
  if LANES == 6 then                                 -- Extreme: mark the split between both hands
    lg.setColor(STEEL[1], STEEL[2], STEEL[3], 0.35)
    lg.rectangle("fill", LANE_X0 + 3 * LANE_W, 0, 1, H)
  end
  -- a beat line every second
  lg.setColor(1, 1, 1, 0.1)
  local first = math.ceil(g.t)
  for b = first, first + 4 do
    local y = math.floor(HIT_Y - (b - g.t) * g.diff.speed)
    if y > 0 then lg.rectangle("fill", LANE_X0, y, LANE_W * LANES, 1) end
  end

  -- receptors
  setUIFont(fontSmall)
  for l = 1, LANES do
    local col = laneColors[l]
    local x = LANE_X0 + (l - 1) * LANE_W + 4
    if g.held[l] then
      lg.setColor(col[1], col[2], col[3], 0.45)
      lg.rectangle("fill", x, HIT_Y - 5, 22, 11, 3)
    end
    lg.setColor(STEEL[1], STEEL[2], STEEL[3], 0.95)
    lg.rectangle("line", x - 0.5, HIT_Y - 5.5, 23, 12, 4)
    lg.setColor(col[1], col[2], col[3], 0.9)
    lg.rectangle("line", x + 0.5, HIT_Y - 4.5, 21, 10, 3)
    lg.setColor(1, 1, 1, 0.7)
    lg.rectangle("fill", x + 3, HIT_Y - 6, 10, 1)
    lg.setColor(1, 1, 1, g.held[l] and 1 or 0.6)
    uiPrint(laneLabels[l], x + 11 - math.floor(fontSmall:getWidth(laneLabels[l]) / 2), HIT_Y + 8)
  end

  -- falling notes
  while g.drawIdx <= #g.chart and HIT_Y - (g.chart[g.drawIdx].t - g.t) * g.diff.speed > H + 10 do
    g.drawIdx = g.drawIdx + 1
  end
  for k = g.drawIdx, #g.chart do
    local c = g.chart[k]
    local y = HIT_Y - (c.t - g.t) * g.diff.speed
    if y < -10 then break end
    if not c.judged then drawGem(c.lane, y)
    elseif c.judged == "miss" then drawGem(c.lane, y, true) end
  end

  for _, s in ipairs(g.sparks) do
    lg.setColor(s.color[1], s.color[2], s.color[3], math.min(1, s.life * 3))
    lg.rectangle("fill", math.floor(s.x), math.floor(s.y), 2, 2)
  end
  for _, p in ipairs(g.popups) do
    local text = p.kind == "miss" and tr.miss or tr.judgements[p.kind]
    setUIFont(fontMedium)
    local y = math.floor(HIT_Y - 40 - (0.6 - p.life) * 30)
    local x = math.floor(W / 2 - fontMedium:getWidth(text) / 2)
    lg.setColor(0, 0, 0, p.life * 1.5)
    uiPrint(text, x + 1, y + 1)
    lg.setColor(p.color[1], p.color[2], p.color[3], math.min(1, p.life * 2.5))
    uiPrint(text, x, y)
  end

  -- score (left side)
  local panelW = math.min(150, LANE_X0 - 10)        -- narrower when the 6-lane highway is wider
  glassPanel(4, 4, panelW, g.combo >= 2 and 68 or 40)
  setUIFont(fontSmall)
  lg.setColor(0.8, 0.75, 0.95)
  local title = lang.pick(g.song.title)
  if fontSmall:getWidth(title) > panelW - 10 then   -- shorten long titles so they stay inside the panel
    while fontSmall:getWidth(title .. "…") > panelW - 10 do title = title:sub(1, -2):gsub("[\128-\191]+$", "") end
    title = title .. "…"
  end
  uiPrint(title, 8, 8)
  setUIFont(fontMedium)
  lg.setColor(1, 1, 1)
  local scoreText = tostring(g.score)
  uiPrint(scoreText, 8, 20)
  setUIFont(fontSmall)
  lg.setColor(STEEL)
  uiPrint(tr.difficulties[difficulty], 14 + fontMedium:getWidth(scoreText), 27)
  if g.combo >= 2 then
    setUIFont(fontSmall)
    lg.setColor(1, 0.85, 0.4)
    uiPrint(tr.combo .. " " .. g.combo, 8, 42)
    local m = multiplier(g.combo)
    if m > 1 then
      setUIFont(fontMedium)
      uiPrint("x" .. m, 8, 52)
    end
  end

  -- crowd meter (right side)
  local bx, by, bh = W - 22, 70, 120
  glassPanel(bx - 4, by - 4, 16, bh + 8)
  lg.setColor(0, 0, 0, 0.5)
  lg.rectangle("fill", bx, by, 8, bh)
  local c = g.crowd
  lg.setColor(c < 0.3 and { 0.95, 0.3, 0.3 } or c < 0.6 and { 1, 0.8, 0.3 } or { 0.4, 0.95, 0.5 })
  local filled = math.floor(bh * c)
  lg.rectangle("fill", bx, by + bh - filled, 8, filled)
  lg.setColor(1, 1, 1, 0.35)
  lg.rectangle("fill", bx + 1, by + bh - filled, 2, filled)
  setUIFont(fontSmall)
  lg.setColor(0.85, 0.8, 0.95)
  uiPrint(tr.crowd, W - 8 - fontSmall:getWidth(tr.crowd), by + bh + 4)

  -- song progress
  lg.setColor(1, 1, 1, 0.15)
  lg.rectangle("fill", 0, 0, W, 2)
  lg.setColor(0.75, 0.65, 1)
  lg.rectangle("fill", 0, 0, math.floor(W * math.max(0, g.t) / g.finish), 2)

  if g.t < 0 then
    centered(tostring(math.ceil(-g.t)), 90, fontBig, { 1, 0.95, 0.8 })
  end
end

local function drawMenu()
  local tr = T()
  scene.draw(clock)
  lg.setColor(0, 0, 0, 0.35)
  lg.rectangle("fill", 0, 0, W, H)
  chromeText("SONATA", 20, fontBig)
  centered(tr.subtitle, 62, fontSmall, { 0.8, 0.75, 0.95 })

  if #songs == 0 then
    centered(tr.no_songs, 120, fontSmall)
    return
  end
  local s = songs[songIndex]
  glassPanel(40, 86, W - 80, 82)
  centered("<  " .. lang.pick(s.title) .. "  >", 94, fontMedium)
  centered(lang.pick(s.composer), 116, fontSmall, { 0.8, 0.75, 0.95 })
  centered(tr.difficulty .. ":  -  " .. tr.difficulties[difficulty] .. "  +", 138, fontSmall,
    DIFF_COLORS[difficulty])
  centered(tr.best .. ": " .. (bests[bestKey()] or 0), 152, fontSmall, { 1, 0.85, 0.4 })
  if math.floor(clock * 2) % 2 == 0 then
    centered(tr.press_play, 176, fontMedium, { 1, 0.95, 0.8 })
  end
  centered(tr.help:format(table.concat(laneLabels, " ")), 212, fontSmall, { 0.7, 0.68, 0.85 })
  centered(tr.own_songs:format(love.filesystem.getSaveDirectory() .. "/songs"), 224, fontSmall,
    { 0.55, 0.53, 0.7 })
  centered(s.credit or "", 240, fontSmall, { 0.5, 0.48, 0.65 })
  setUIFont(fontSmall)
  lg.setColor(0.6, 0.58, 0.75)
  uiPrint(tr.name, 6, 4)
end

local function drawResult()
  local tr = T()
  scene.draw(clock)
  lg.setColor(0, 0, 0, 0.5)
  lg.rectangle("fill", 0, 0, W, H)
  local r = result
  glassPanel(40, 80, W - 80, 80)
  if r.lost then
    centered(tr.crowd_left, 40, fontMedium, { 0.95, 0.5, 0.5 })
    centered(tr.try_again, 64, fontSmall, { 0.8, 0.75, 0.95 })
  else
    chromeText(r.grade, 18, fontBig)
    centered(tr.accuracy:format(math.floor(r.accuracy * 100 + 0.5)), 64, fontSmall)
  end
  centered(tr.score:format(r.score), 86, fontMedium)
  if r.newBest then centered(tr.new_best, 108, fontSmall, { 1, 0.85, 0.4 }) end
  centered(tr.max_combo:format(r.maxCombo), 126, fontSmall)
  centered(tr.tally:format(r.counts[1], r.counts[2], r.counts[3], r.counts[4]), 142, fontSmall,
    { 0.8, 0.75, 0.95 })
  if math.floor(clock * 2) % 2 == 0 then centered(tr.continue, 190, fontMedium, { 1, 0.95, 0.8 }) end
end

local function drawLoading()
  lg.clear(0.03, 0.02, 0.1)
  centered(T().tuning, 110, fontMedium, { 1, 0.95, 0.8 })
  local f = piano.total > 0 and piano.done / piano.total or 1
  lg.setColor(0.3, 0.25, 0.5)
  lg.rectangle("fill", 128, 140, 200, 6)
  lg.setColor(0.75, 0.65, 1)
  lg.rectangle("fill", 128, 140, math.floor(200 * f), 6)
end

---------------------------------------------------------------- test mode
local shots = {}
local pendingShot, shotCanvas
local function screenshot(name)
  if shots[name] then return end
  shots[name] = true
  pendingShot = name                     -- taken at the end of the next love.draw
end

local function testUpdate()
  if state == "menu" then
    if clock > 1 and not shots.menu then
      screenshot("menu")
    elseif shots.menu and not pendingShot then
      local wanted = os.getenv("SONATA_SONG")
      for i, s in ipairs(songs) do
        if wanted and s.file:find(wanted, 1, true) then songIndex = i end
      end
      difficulty = tonumber(os.getenv("SONATA_DIFF") or "2"); startGame()
    end
  elseif state == "playing" then
    local g = game
    for k = g.judgeIdx, math.min(#g.chart, g.judgeIdx + 3) do   -- plays by itself, missing on purpose sometimes
      local c = g.chart[k]
      if not c.judged and g.t >= c.t and k % 9 ~= 0 then press(c.lane); g.held[c.lane] = false end
    end
    if g.t > 10 and not shots.fps then
      shots.fps = true
      print(("fps while playing: %d"):format(love.timer.getFPS()))
    end
    if g.t > 12 then screenshot("game") end
    if g.t > 25 then finishGame(false) end
  elseif state == "result" then
    screenshot("result")
    love.event.quit()
  end
end

---------------------------------------------------------------- LÖVE callbacks
function love.load()
  lg.setDefaultFilter("nearest", "nearest")
  lg.setLineStyle("rough")
  canvas = lg.newCanvas(W, H)
  -- DejaVu Sans: free font with Latin and Cyrillic letters (drawn at screen resolution)
  fontSmall, fontMedium, fontBig = uiFontProxy("small"), uiFontProxy("medium"), uiFontProxy("big")
  scene.load(W, H)
  loadSettings()
  if TEST and os.getenv("SONATA_LANG") then lang.current = os.getenv("SONATA_LANG") end
  if TEST then love.window.setMode(1365, 768, { fullscreen = false }) end   -- same size as the netbook screen
  loadSongs()
  if TEST then
    for _, song in ipairs(songs) do print(("song %-32s %5d notes  %s"):format(song.file, #song.notes, song.instrument)) end
  end
  updateLaneLabels()
  local used = {}
  for _, s in ipairs(songs) do
    used[s.instrument] = used[s.instrument] or {}
    for _, n in ipairs(s.notes) do
      if n[6] ~= DRUM_CHANNEL then used[s.instrument][n[2]] = true end
    end
  end
  piano.prepare(used)
  love.mouse.setVisible(false)
end

function love.update(dt)
  dt = math.min(dt, 0.1)                -- if the PC stalls for a moment, do not jump ahead
  clock = clock + dt
  if TEST then testUpdate() end
  if state == "loading" then
    if piano.step() then state = "menu" end
  elseif state == "playing" then
    updateGame(dt)
  end
  if state ~= "paused" then piano.cleanup() end
end

function love.draw()
  local tr = T()
  local ww, wh = lg.getDimensions()
  local s = math.max(1, math.floor(math.min(ww / W, wh / H)))
  updateUIScale(s)
  textQueue = {}

  lg.setCanvas(canvas)
  lg.clear(0, 0, 0)
  if state == "loading" then drawLoading()
  elseif state == "menu" then drawMenu()
  elseif state == "playing" or state == "paused" then
    drawGame()
    if state == "paused" then
      textQueue = {}                    -- hide the game text behind the pause overlay
      lg.setColor(0, 0, 0, 0.6)
      lg.rectangle("fill", 0, 0, W, H)
      glassPanel(100, 80, W - 200, 80)
      chromeText(tr.paused, 88, fontBig)
      centered(tr.pause_help, 140, fontSmall)
    end
  elseif state == "result" then drawResult() end
  lg.setCanvas()

  -- in test mode the final frame (pixel art + sharp text) is also saved as a PNG
  if pendingShot then
    if not shotCanvas or shotCanvas:getWidth() ~= ww or shotCanvas:getHeight() ~= wh then
      shotCanvas = lg.newCanvas(ww, wh)
    end
    lg.setCanvas(shotCanvas)
    lg.clear(0, 0, 0)
  end
  local ox, oy = math.floor((ww - W * s) / 2), math.floor((wh - H * s) / 2)
  lg.setColor(1, 1, 1)
  lg.draw(canvas, ox, oy, 0, s, s)
  flushText(ox, oy, s)
  if pendingShot then
    lg.setCanvas()
    lg.setColor(1, 1, 1)
    lg.draw(shotCanvas)
    shotCanvas:newImageData():encode("png", "test-" .. lang.current .. "-" .. pendingShot .. ".png")
    print(("shot %s-%s  %dx%d  fps=%d  lua_mem=%dKB"):format(lang.current, pendingShot, ww, wh,
      love.timer.getFPS(), collectgarbage("count")))
    pendingShot = nil
  end
end

---------------------------------------------------------------- input
local function action(a)              -- menu actions, from keyboard or gamepad
  if a == "language" and state ~= "playing" then
    lang.next()
    love.filesystem.write("language.txt", lang.current)
    return
  end
  if state == "menu" then
    if #songs == 0 then
      if a == "back" then love.event.quit() end
      return
    end
    if a == "up" then songIndex = (songIndex - 2) % #songs + 1
    elseif a == "down" then songIndex = songIndex % #songs + 1
    elseif a == "left" then difficulty = math.max(1, difficulty - 1); setLayout(layoutFor(difficulty))
    elseif a == "right" then difficulty = math.min(#DIFFICULTIES, difficulty + 1); setLayout(layoutFor(difficulty))
    elseif a == "accept" then startGame()
    elseif a == "back" then love.event.quit() end
  elseif state == "playing" then
    if a == "back" then
      piano.pause()
      state = "paused"
    end
  elseif state == "paused" then
    if a == "accept" then
      piano.resume()
      state = "playing"
    elseif a == "back" then
      piano.silence()
      state = "menu"
    end
  elseif state == "result" then
    if a == "accept" or a == "back" then state = "menu" end
  end
end

local MENU_KEYS = { up = "up", down = "down", left = "left", right = "right", tab = "language",
  ["return"] = "accept", kpenter = "accept", space = "accept", escape = "back" }

function love.keypressed(key, scancode, isrepeat)
  if key == "f11" then
    love.window.setFullscreen(not love.window.getFullscreen(), "desktop")
    return
  end
  if state == "playing" and SCANCODE_LANE[scancode] then
    if not isrepeat then press(SCANCODE_LANE[scancode]) end
    return
  end
  if MENU_KEYS[key] then action(MENU_KEYS[key]) end
end

function love.keyreleased(_, scancode)
  if game and SCANCODE_LANE[scancode] then game.held[SCANCODE_LANE[scancode]] = false end
end

-- the keyboard layout may change while the game is open
function love.focus(focused)
  if focused then updateLaneLabels() end
end

local MENU_BUTTONS = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
  a = "accept", start = "accept", back = "back", b = "back", y = "language" }

function love.gamepadpressed(_, button)
  if state == "playing" then
    if BUTTON_LANE[button] then press(BUTTON_LANE[button]) return end
    if button == "start" or button == "back" then action("back") end
    return
  end
  if state == "paused" and button == "start" then action("accept") return end
  if MENU_BUTTONS[button] then action(MENU_BUTTONS[button]) end
end

function love.gamepadreleased(_, button)
  if game and BUTTON_LANE[button] then game.held[BUTTON_LANE[button]] = false end
end

-- Generic joysticks that LÖVE does not recognise as gamepads: buttons 1-4 (or 1-6) are the lanes
function love.joystickpressed(joy, button)
  if joy:isGamepad() then return end
  if state == "playing" and button >= 1 and button <= LANES then
    press(button)
  elseif button == 10 or button == 1 then
    action(state == "playing" and "back" or "accept")
  end
end

function love.joystickreleased(joy, button)
  if not joy:isGamepad() and game and button >= 1 and button <= LANES then game.held[button] = false end
end

function love.joystickhat(joy, _, dir)
  if joy:isGamepad() or state == "playing" then return end
  local m = { u = "up", d = "down", l = "left", r = "right" }
  if m[dir] then action(m[dir]) end
end
