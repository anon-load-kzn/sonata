-- Synthesizer: every note is generated once (at load time) and then simply cloned
-- each time it is played. Very light on CPU and memory.
--   Instruments: "piano" (soft, long decay) and "fm" (bright 16-bit console style pluck).
--   Drums: General MIDI percussion (channel 10) -> kick, snare, hi-hats, toms, crash.
local ffi = require("ffi")

local piano = {}

local RATE = 22050        -- samples per second (FM-radio quality: plenty for this)
local MAX_VOICES = 48     -- maximum sounds playing at the same time
local CACHE = "synth-v2/" -- generated notes are cached in the save folder: instant load next time
local samples = {}        -- "instrument:note" -> template Source
local drums = {}
local pending = {}
local voices = {}
local missSound

piano.total, piano.done = 0, 0

local function frequency(n) return 440 * 2 ^ ((n - 69) / 12) end

local INSTRUMENTS = {
  piano = {
    length = function(n) return 2.6 * math.min(1.4, math.max(0.6, 1.2 - (n - 60) / 50)) end,
    tau = function(len) return len / 4 end,
    harmonics = { 1.0, 0.42, 0.2, 0.1, 0.05 },
    decay = function(h) return 0.8 + 0.7 * h end,
    chorus = 0.55, attack = 0.004, gain = 0.22,
  },
  fm = {
    length = function(n) return n < 52 and 0.9 or 0.7 end,
    tau = function(len) return len / 2.2 end,
    harmonics = { 1.0, 0.75, 0.5, 0.38, 0.26, 0.16, 0.1 },
    decay = function(h) return 0.5 + 0.45 * h end,
    chorus = 0.35, attack = 0.002, gain = 0.15,
  },
}

-- One note: a few harmonics that fade out on their own (higher ones faster).
-- Speed trick: each sine wave is produced by a recurrence (one multiply-add per sample)
-- instead of calling sin() and exp() per sample, and samples are written straight to
-- memory through LuaJIT's FFI.
local function makeNote(instrument, n)
  local ins = INSTRUMENTS[instrument] or INSTRUMENTS.piano
  local f = frequency(n)
  local length = ins.length(n)
  local count = math.floor(length * RATE)
  local sd = love.sound.newSoundData(count, RATE, 16, 1)
  local out = ffi.cast("int16_t*", sd:getFFIPointer())
  local path = CACHE .. instrument .. "-" .. n .. ".raw"

  local cached = love.filesystem.getInfo(path) and love.filesystem.read(path)
  if cached and #cached == count * 2 then
    ffi.copy(out, cached, #cached)
    return love.audio.newSource(sd, "static")
  end

  local w = 2 * math.pi * f / RATE
  local tau = ins.tau(length)
  -- each oscillator: {amplitude, 2cos(w), previous sample, current sample, envelope, decay per sample}
  local osc = {}
  local function add(amp, wh, phase, decay)
    osc[#osc + 1] = { amp, 2 * math.cos(wh), math.sin(phase - wh), math.sin(phase), 1, math.exp(-decay / RATE) }
  end
  add(ins.chorus, w * 1.0012, 0, 1 / tau)              -- second string / voice, slightly detuned
  for h = 1, #ins.harmonics do
    if f * h < RATE / 2 - 800 then add(ins.harmonics[h], w * h, h, ins.decay(h) / tau) end
  end
  local attack = math.floor(ins.attack * RATE)
  local release = math.floor(0.02 * RATE)              -- tiny fade at the very end: no clicks
  local scale = ins.gain * 32767
  for i = 0, count - 1 do
    local v = 0
    for k = 1, #osc do
      local o = osc[k]
      local s = o[2] * o[4] - o[3]
      o[3], o[4] = o[4], s
      v = v + o[1] * s * o[5]
      o[5] = o[5] * o[6]
    end
    if i < attack then v = v * i / attack end
    if i > count - release then v = v * (count - i) / release end
    v = v * scale
    if v > 32767 then v = 32767 elseif v < -32768 then v = -32768 end
    out[i] = v
  end
  love.filesystem.createDirectory(CACHE)
  love.filesystem.write(path, sd:getString())
  return love.audio.newSource(sd, "static")
end

---------------------------------------------------------------- drums
local function render(seconds, fn)
  local count = math.floor(seconds * RATE)
  local sd = love.sound.newSoundData(count, RATE, 16, 1)
  local out = ffi.cast("int16_t*", sd:getFFIPointer())
  local rnd = love.math.newRandomGenerator(7)
  local state = { phase = 0, last = 0 }
  for i = 0, count - 1 do
    local v = fn(i / RATE, rnd, state) * 32767
    if v > 32767 then v = 32767 elseif v < -32768 then v = -32768 end
    out[i] = v
  end
  return love.audio.newSource(sd, "static")
end

local function sweep(from, to, speed, t, st)  -- sine whose pitch falls (kick drums, toms)
  local f = to + (from - to) * math.exp(-t * speed)
  st.phase = st.phase + 2 * math.pi * f / RATE
  return math.sin(st.phase)
end

local function hiss(rnd, st)                   -- high-passed noise (cymbals)
  local x = rnd:random() * 2 - 1
  local v = x - st.last
  st.last = x
  return v * 0.5
end

local function makeDrums()
  drums.kick = render(0.35, function(t, _, st) return sweep(160, 45, 30, t, st) * math.exp(-t * 9) * 0.75 end)
  drums.tom = render(0.35, function(t, _, st) return sweep(260, 110, 18, t, st) * math.exp(-t * 10) * 0.5 end)
  drums.snare = render(0.25, function(t, rnd, st)
    return ((rnd:random() * 2 - 1) * 0.55 * math.exp(-t * 20) + sweep(220, 180, 40, t, st) * 0.35 * math.exp(-t * 35))
  end)
  drums.rim = render(0.08, function(t, rnd, st)
    return (sweep(1200, 900, 30, t, st) * 0.4 + (rnd:random() * 2 - 1) * 0.2) * math.exp(-t * 60)
  end)
  drums.hat = render(0.06, function(t, rnd, st) return hiss(rnd, st) * math.exp(-t * 70) * 0.5 end)
  drums.openhat = render(0.3, function(t, rnd, st) return hiss(rnd, st) * math.exp(-t * 11) * 0.4 end)
  drums.crash = render(1.2, function(t, rnd, st) return hiss(rnd, st) * math.exp(-t * 3.5) * 0.45 end)
end

-- General MIDI percussion numbers -> our drum sounds
local GM_DRUMS = {
  [35] = "kick", [36] = "kick", [37] = "rim", [38] = "snare", [39] = "snare", [40] = "snare",
  [41] = "tom", [43] = "tom", [45] = "tom", [47] = "tom", [48] = "tom", [50] = "tom",
  [42] = "hat", [44] = "hat", [46] = "openhat", [51] = "hat", [53] = "hat", [59] = "hat",
  [49] = "crash", [52] = "crash", [55] = "crash", [57] = "crash",
}

local function makeMissSound()
  return render(0.12, function(t, rnd)
    return (math.sin(2 * math.pi * 70 * t) * 0.7 + (rnd:random() - 0.5) * 0.4) * math.exp(-t * 30) * 0.3
  end)
end

---------------------------------------------------------------- public API
-- used = { piano = {[60]=true, ...}, fm = {...} }; piano.step() then generates them a few at a time
function piano.prepare(used)
  pending = {}
  for instrument, notes in pairs(used) do
    for n in pairs(notes) do
      if not samples[instrument .. ":" .. n] then pending[#pending + 1] = { instrument, n } end
    end
  end
  table.sort(pending, function(a, b) return a[1] .. a[2] < b[1] .. b[2] end)
  piano.total, piano.done = #pending, 0
  if not missSound then
    missSound = makeMissSound()
    makeDrums()
  end
end

-- Generates notes for ~30 ms per frame so the loading screen never freezes. Returns true when finished.
function piano.step()
  local start = love.timer.getTime()
  while #pending > 0 and love.timer.getTime() - start < 0.03 do
    local p = table.remove(pending, 1)
    samples[p[1] .. ":" .. p[2]] = makeNote(p[1], p[2])
    piano.done = piano.done + 1
  end
  return #pending == 0
end

local function sound(source, volume)
  local s = source:clone()
  s:setVolume(math.min(1, volume))
  s:play()
  voices[#voices + 1] = s
  if #voices > MAX_VOICES then
    table.remove(voices, 1):stop()
  end
end

function piano.play(n, volume, instrument)
  instrument = INSTRUMENTS[instrument] and instrument or "piano"
  local key = instrument .. ":" .. n
  if not samples[key] then samples[key] = makeNote(instrument, n) end
  sound(samples[key], volume or 0.6)
end

function piano.drum(n, volume)
  sound(drums[GM_DRUMS[n] or "hat"], volume or 0.6)
end

function piano.miss()
  sound(missSound, 0.5)
end

-- Forget voices that have finished playing
function piano.cleanup()
  for i = #voices, 1, -1 do
    if not voices[i]:isPlaying() then table.remove(voices, i) end
  end
end

local paused
function piano.pause() paused = love.audio.pause() end
function piano.resume()
  if paused then love.audio.play(paused) end
  paused = nil
end
function piano.silence()
  love.audio.stop()
  voices, paused = {}, nil
end

return piano
