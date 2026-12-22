-- "Hi-bit" night landscape: dithered sky gradient, moon, hills and lake.
-- Everything static is drawn ONCE into an image; moving parts
-- (stars, clouds, moon reflection) are drawn every frame.
local scene = {}

local W, H, background
local HORIZON = 196
local MOON_X, MOON_Y, MOON_R = 372, 50, 18
local stars, clouds = {}, {}

-- 4x4 Bayer matrix: decides which pixels "jump" to the next color
local BAYER = { { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 } }

local function hex(s)
  return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 }
end

local SKY = { hex "08061c", hex "120f30", hex "1d1845", hex "2c2158", hex "402b68", hex "5b3772", hex "7a4778" }
local LAKE = { hex "1a1840", hex "121232", hex "0c0c24", hex "070718" }
local MOON = { hex "a89c7c", hex "cfc4a0", hex "ece4c4", hex "fffbe6" }
local GLOW = hex "6b5a8c"
local FAR_HILL = hex "1b1636"
local NEAR_HILL = hex "0f0c22"

local function threshold(x, y) return (BAYER[y % 4 + 1][x % 4 + 1] + 0.5) / 16 end

local function dither(palette, f, x, y)
  f = math.max(0, math.min(1, f))
  local level = f * (#palette - 1)
  local base = math.floor(level)
  local idx = base + 1 + ((level - base) > threshold(x, y) and 1 or 0)
  return palette[math.min(#palette, idx)]
end

local function farHill(x) return 170 + 7 * math.sin(x * 0.018 + 0.5) + 4 * math.sin(x * 0.047) end
local function nearHill(x) return 184 + 6 * math.sin(x * 0.025 + 2) + 3 * math.sin(x * 0.07 + 1) end

local CRATERS = { { -6, -4, 4 }, { 5, 3, 3 }, { -2, 7, 2 }, { 7, -7, 2 }, { -9, 5, 2 } }

function scene.load(w, h)
  W, H = w, h
  local img = love.image.newImageData(W, H)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local c
      if y >= HORIZON then
        c = dither(LAKE, (y - HORIZON) / (H - HORIZON), x, y)
      elseif y >= nearHill(x) then
        c = NEAR_HILL
      elseif y >= farHill(x) then
        c = FAR_HILL
      else
        c = dither(SKY, y / HORIZON, x, y)
        local dx, dy = x - MOON_X, y - MOON_Y
        local d = math.sqrt(dx * dx + dy * dy)
        if d < MOON_R then
          local f = 0.75 - (dx + dy) / (MOON_R * 3)       -- light from the upper left
          for _, cr in ipairs(CRATERS) do
            local ex, ey = dx - cr[1], dy - cr[2]
            if ex * ex + ey * ey < cr[3] * cr[3] then f = f - 0.3 end
          end
          c = dither(MOON, f, x, y)
        elseif d < MOON_R + 18 then                       -- glow around the moon
          local f = (1 - (d - MOON_R) / 18) * 0.55
          if f > threshold(x, y) then
            c = { (c[1] + GLOW[1]) / 2, (c[2] + GLOW[2]) / 2, (c[3] + GLOW[3]) / 2 }
          end
        end
      end
      img:setPixel(x, y, c[1], c[2], c[3], 1)
    end
  end
  background = love.graphics.newImage(img)

  local rnd = love.math.newRandomGenerator(14)  -- fixed seed: always the same sky
  for _ = 1, 70 do
    local x, y = rnd:random(0, W - 1), rnd:random(0, 160)
    local dx, dy = x - MOON_X, y - MOON_Y
    if dx * dx + dy * dy > (MOON_R + 20) ^ 2 and y < farHill(x) - 3 then
      stars[#stars + 1] = { x = x, y = y, phase = rnd:random() * 6.3, vel = 0.6 + rnd:random() * 2.2,
        big = rnd:random() < 0.12 }
    end
  end
  for i = 1, 4 do
    clouds[i] = { x = rnd:random(0, W), y = 20 + i * 24 + rnd:random(0, 10), v = 2 + rnd:random() * 3,
      len = 30 + rnd:random(0, 40) }
  end
end

function scene.draw(t)
  local lg = love.graphics
  lg.setColor(1, 1, 1)
  lg.draw(background, 0, 0)

  for _, e in ipairs(stars) do
    local a = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * e.vel + e.phase))
    lg.setColor(1, 0.97, 0.88, a)
    lg.rectangle("fill", e.x, e.y, 1, 1)
    if e.big and a > 0.8 then
      lg.setColor(1, 0.97, 0.88, (a - 0.8) * 3)
      lg.rectangle("fill", e.x - 1, e.y, 3, 1)
      lg.rectangle("fill", e.x, e.y - 1, 1, 3)
    end
  end

  for _, n in ipairs(clouds) do
    local x = math.floor((n.x + t * n.v) % (W + 90) - 60)
    lg.setColor(0.22, 0.17, 0.36, 0.7)
    lg.rectangle("fill", x, n.y, n.len, 3)
    lg.rectangle("fill", x + 6, n.y - 2, n.len - 16, 2)
    lg.setColor(0.32, 0.24, 0.45, 0.6)
    lg.rectangle("fill", x + 10, n.y - 3, n.len - 26, 1)
  end

  -- moon reflection shimmering on the water
  for k = 0, 11 do
    local y = HORIZON + 2 + k * 5
    local width = math.floor(MOON_R * 1.5 * (1 - k * 0.05) * (0.55 + 0.45 * math.sin(t * 2.1 + k * 1.7)))
    local x = math.floor(MOON_X - width / 2 + math.sin(t * 1.3 + k) * 2)
    lg.setColor(1, 0.96, 0.82, 0.55 - k * 0.04)
    lg.rectangle("fill", x, y, width, 1)
  end
end

return scene
