-- Synthesized piano: each note is generated once (at load time) and then
-- simply cloned every time it is played. Very light on CPU and memory.
local ffi = require("ffi")

local piano = {}

local RATE = 22050        -- samples per second (FM-radio quality: plenty for this)
local MAX_VOICES = 40     -- maximum notes sounding at the same time
local CACHE = "piano-v1/" -- generated notes are cached in the save folder: instant load next time
local samples = {}        -- MIDI note -> template Source
local pending = {}
local voices = {}
local missSound

piano.total, piano.done = 0, 0

local function frequency(n) return 440 * 2 ^ ((n - 69) / 12) end

-- One piano note: a few harmonics that fade out on their own (higher ones faster).
-- Speed trick: each sine wave is produced by a recurrence (one multiply-add per sample)
-- instead of calling sin() and exp() per sample, and samples are written straight to
-- memory through LuaJIT's FFI.
local function makeNote(n)
  local f = frequency(n)
  local length = 2.6 * math.min(1.4, math.max(0.6, 1.2 - (n - 60) / 50))
  local count = math.floor(length * RATE)
  local sd = love.sound.newSoundData(count, RATE, 16, 1)
  local out = ffi.cast("int16_t*", sd:getFFIPointer())
  local path = CACHE .. n .. ".raw"

  local cached = love.filesystem.getInfo(path) and love.filesystem.read(path)
  if cached and #cached == count * 2 then
    ffi.copy(out, cached, #cached)
    return love.audio.newSource(sd, "static")
  end

  local w = 2 * math.pi * f / RATE
  local tau = length / 4
  -- each oscillator: {amplitude, 2cos(w), previous sample, current sample, envelope, decay per sample}
  local osc = {}
  local function add(amp, wh, phase, decay)
    osc[#osc + 1] = { amp, 2 * math.cos(wh), math.sin(phase - wh), math.sin(phase), 1, math.exp(-decay / RATE) }
  end
  add(0.55, w * 1.0012, 0, 1 / tau)                    -- second string, slightly detuned
  local harmonics = { 1.0, 0.42, 0.2, 0.1, 0.05 }
  for h = 1, #harmonics do
    if f * h < RATE / 2 - 800 then add(harmonics[h], w * h, h, (0.8 + 0.7 * h) / tau) end
  end
  local attack = math.floor(0.004 * RATE)
  local scale = 0.22 * 32767
  for i = 0, count - 1 do
    local v = 0
    for k = 1, #osc do
      local o = osc[k]
      local s = o[2] * o[4] - o[3]
      o[3], o[4] = o[4], s
      v = v + o[1] * s * o[5]
      o[5] = o[5] * o[6]
    end
    if i < attack then v = v * i / attack end           -- hammer attack
    v = v * scale
    if v > 32767 then v = 32767 elseif v < -32768 then v = -32768 end
    out[i] = v
  end
  love.filesystem.createDirectory(CACHE)
  love.filesystem.write(path, sd:getString())
  return love.audio.newSource(sd, "static")
end

local function makeMissSound()
  local count = math.floor(0.12 * RATE)
  local sd = love.sound.newSoundData(count, RATE, 16, 1)
  for i = 0, count - 1 do
    local t = i / RATE
    local v = math.sin(2 * math.pi * 70 * t) * 0.7 + (love.math.random() - 0.5) * 0.4
    sd:setSample(i, v * math.exp(-t * 30) * 0.3)
  end
  return love.audio.newSource(sd, "static")
end

-- Takes the set of notes that will be used; piano.step() generates them a few at a time
function piano.prepare(used)
  pending = {}
  for n in pairs(used) do
    if not samples[n] then pending[#pending + 1] = n end
  end
  table.sort(pending)
  piano.total, piano.done = #pending, 0
  missSound = missSound or makeMissSound()
end

-- Generates notes for ~30 ms per frame so the loading screen never freezes. Returns true when finished.
function piano.step()
  local start = love.timer.getTime()
  while #pending > 0 and love.timer.getTime() - start < 0.03 do
    local n = table.remove(pending, 1)
    samples[n] = makeNote(n)
    piano.done = piano.done + 1
  end
  return #pending == 0
end

local function sound(source, volume)
  local s = source:clone()
  s:setVolume(volume)
  s:play()
  voices[#voices + 1] = s
  if #voices > MAX_VOICES then
    table.remove(voices, 1):stop()
  end
end

function piano.play(n, volume)
  if not samples[n] then samples[n] = makeNote(n) end
  sound(samples[n], volume or 0.6)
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
