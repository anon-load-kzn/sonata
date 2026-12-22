-- Standard MIDI File reader (format 0 and 1), pure Lua.
-- midi.read(bytes) -> list of notes {time_s, note, duration_s, velocity_0_1, track, channel}
-- Channel 9 (shown as "10" in most programs) is percussion in General MIDI.
local midi = {}

local byte = string.byte

local function u32(s, i) local a, b, c, d = byte(s, i, i + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
local function u16(s, i) local a, b = byte(s, i, i + 1) return a * 256 + b end

local function vlq(s, i)               -- variable-length quantity, 7 bits per byte
  local v = 0
  repeat
    local b = byte(s, i)
    i = i + 1
    v = v * 128 + b % 128
  until b < 128
  return v, i
end

function midi.read(s)
  if s:sub(1, 4) ~= "MThd" then return nil, "not a MIDI file" end
  local nTracks, division = u16(s, 11), u16(s, 13)
  if division >= 0x8000 then return nil, "SMPTE time division is not supported" end

  local events = {}                    -- {tick, order, kind, a, b, c, d}
  local i = 9 + u32(s, 5)
  for track = 0, nTracks - 1 do
    while i <= #s - 8 and s:sub(i, i + 3) ~= "MTrk" do i = i + 8 + u32(s, i + 4) end
    if i > #s - 8 then break end
    local finish = i + 8 + u32(s, i + 4)
    i = i + 8
    local tick, status = 0, 0
    while i < finish do
      local delta
      delta, i = vlq(s, i)
      tick = tick + delta
      local b = byte(s, i)
      if b == 0xFF then                -- meta event
        local kind = byte(s, i + 1)
        local len
        len, i = vlq(s, i + 2)
        if kind == 0x51 then           -- tempo change (microseconds per quarter note)
          local x, y, z = byte(s, i, i + 2)
          events[#events + 1] = { tick, 0, "tempo", (x * 256 + y) * 256 + z }
        end
        i = i + len
      elseif b == 0xF0 or b == 0xF7 then -- system exclusive
        local len
        len, i = vlq(s, i + 1)
        i = i + len
      else
        if b >= 0x80 then status = b; i = i + 1 end   -- otherwise: running status
        local kind, channel = status - status % 16, status % 16
        if kind == 0xC0 or kind == 0xD0 then
          i = i + 1
        else
          local d1, d2 = byte(s, i, i + 1)
          i = i + 2
          if kind == 0x90 and d2 > 0 then
            events[#events + 1] = { tick, 2, "on", track, channel, d1, d2 }
          elseif kind == 0x80 or kind == 0x90 then
            events[#events + 1] = { tick, 1, "off", track, channel, d1 }
          end
        end
      end
    end
    i = finish
  end
  table.sort(events, function(a, b)
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[2] < b[2]
  end)

  -- ticks -> seconds following the tempo map, then pair note-on with note-off
  local tempo, lastTick, lastSec = 500000, 0, 0
  local open, notes = {}, {}
  for _, e in ipairs(events) do
    local sec = lastSec + (e[1] - lastTick) * tempo / division / 1e6
    lastTick, lastSec = e[1], sec
    if e[3] == "tempo" then
      tempo = e[4]
    else
      local key = e[4] * 4096 + e[5] * 128 + e[6]
      if e[3] == "on" then
        local stack = open[key] or {}
        open[key] = stack
        stack[#stack + 1] = { sec, e[7] }
      else
        local stack = open[key]
        if stack and #stack > 0 then
          local start = table.remove(stack, 1)
          notes[#notes + 1] = { start[1], e[6], math.max(sec - start[1], 0.05), start[2] / 127, e[4], e[5] }
        end
      end
    end
  end
  table.sort(notes, function(a, b)
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[2] < b[2]
  end)
  return notes
end

-- Song description file (same name as the .mid, ending in .txt), lines like "title_en = Spring".
function midi.readInfo(text)
  local info = {}
  for line in (text or ""):gmatch("[^\r\n]+") do
    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if k and not line:match("^%s*#") then info[k] = v end
  end
  return info
end

return midi
