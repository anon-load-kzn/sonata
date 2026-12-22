-- User interface text in every supported language.
-- To add a language: copy the "en" block, translate it and add its code to lang.order.
local lang = {}

lang.order = { "en", "ru" }

lang.text = {
  en = {
    name = "English",
    tuning = "Tuning the piano...",
    subtitle = "a rhythm game with classical music",
    no_songs = "No songs found in the 'songs' folder",
    difficulty = "Difficulty",
    best = "Best",
    press_play = "ENTER to play",
    help = "Keys: %s   ·   Arrows: choose   ·   Tab: language   ·   Esc: quit   ·   F11: window",
    difficulties = { "Easy", "Normal", "Hard", "Extreme" },
    judgements = { "PERFECT!", "GOOD", "OK" },
    miss = "MISS",
    combo = "COMBO",
    crowd = "CROWD",
    paused = "PAUSED",
    pause_help = "Enter: resume   ·   Esc: back to menu",
    crowd_left = "The crowd walked out...",
    try_again = "Try again, or on Easy!",
    accuracy = "Accuracy: %d %%",
    score = "Score: %d",
    new_best = "NEW BEST!",
    max_combo = "Max combo: %d",
    tally = "Perfect %d   ·   Good %d   ·   OK %d   ·   Miss %d",
    continue = "ENTER to continue",
    own_songs = "Your own songs: put .mid files in %s",
  },
  ru = {
    name = "Русский",
    tuning = "Настраиваем пианино...",
    subtitle = "ритм-игра с классической музыкой",
    no_songs = "В папке 'songs' нет мелодий",
    difficulty = "Сложность",
    best = "Рекорд",
    press_play = "ENTER — играть",
    help = "Клавиши: %s   ·   Стрелки: выбор   ·   Tab: язык   ·   Esc: выход   ·   F11: окно",
    difficulties = { "Легко", "Нормально", "Сложно", "Экстрим" },
    judgements = { "ИДЕАЛЬНО!", "ХОРОШО", "НЕПЛОХО" },
    miss = "МИМО",
    combo = "КОМБО",
    crowd = "ПУБЛИКА",
    paused = "ПАУЗА",
    pause_help = "Enter: продолжить   ·   Esc: в меню",
    crowd_left = "Публика ушла...",
    try_again = "Попробуйте ещё раз или на лёгком уровне!",
    accuracy = "Точность: %d %%",
    score = "Очки: %d",
    new_best = "НОВЫЙ РЕКОРД!",
    max_combo = "Макс. комбо: %d",
    tally = "Идеально %d   ·   Хорошо %d   ·   Неплохо %d   ·   Мимо %d",
    continue = "ENTER — продолжить",
    own_songs = "Свои мелодии: положите файлы .mid в %s",
  },
}

-- Default language: Russian if the system language is Russian, otherwise English
lang.current = ((os.getenv("LANG") or ""):sub(1, 2) == "ru") and "ru" or "en"

function lang.t() return lang.text[lang.current] end

-- Pick the right translation from a {en=..., ru=...} table (or return plain strings as is)
function lang.pick(value)
  if type(value) ~= "table" then return value or "" end
  return value[lang.current] or value.en or ""
end

function lang.next()
  for i, code in ipairs(lang.order) do
    if code == lang.current then
      lang.current = lang.order[i % #lang.order + 1]
      return
    end
  end
end

return lang
