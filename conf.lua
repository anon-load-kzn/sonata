-- LÖVE window settings (read before the game starts)
function love.conf(t)
  t.identity = "sonata"          -- save folder: ~/.local/share/love/sonata
  t.version = "11.5"
  t.window.title = "Sonata"
  t.window.width = 1365          -- 455 x 3
  t.window.height = 768          -- 256 x 3
  t.window.fullscreen = true
  t.window.fullscreentype = "desktop"
  t.window.vsync = 1             -- 60 fps without wasting CPU
  t.modules.physics = false      -- not needed: less memory
  t.modules.video = false
end
