-- The equipment key hint in the game's text language (1.0.6): our word after the game's button glyph. English must be
-- exactly as before and never fetched.
local su_lang = require("su_lang")
local settings = require("equipment.settings")
local asked = {}
local function japanese(key) asked[#asked + 1] = key; return key == "$menu_pause_0007_0001" and "はい" or nil end
local function english(key) asked[#asked + 1] = key; return key == "$menu_pause_0007_0001" and "Yes" or ("EN " .. key) end

su_lang.configure({ lookup = japanese, log = function() end })
assert(settings.hint_text({ key = "F3", pad_button = "Gamepad_Special_Right" }) == "<button=options> 装備変更")
assert(settings.hint_text({ key = "F3", pad_button = "off" }) == "F3  装備変更")

asked = {}
su_lang.configure({ lookup = english, log = function() end })
assert(settings.hint_text({ key = "F3", pad_button = "Gamepad_Special_Right" }) == "<button=options> Equipment")
assert(settings.hint_text({ key = "F3", pad_button = "off" }) == "F3  Equipment")
for _, key in ipairs(asked) do assert(key == "$menu_pause_0007_0001", "English fetched " .. key) end
su_lang.configure(nil)
