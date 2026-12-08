-- The panel: plain UMG widgets built at runtime (no Blueprint assets), with the game's HUD sprite behind them, as
-- Battle Meters' and Training Dummy's overlay.lua do (the game's EndTextBlock and EndImage draw nothing when made at
-- runtime, so text is the engine's Roboto). Draws a view from meters_view.lua. Called on the game thread.
--
-- Layout, in 1920x1080 units from the panel's top left:
--   tabs (Damage / Tanking / Healing, the shown one bright and underlined)            timer
--   the setup in Custom Training's words, behaviour
--   Wave N   Last clear m:ss (when Custom Training sends waves)
--   what the big number is                                                     big number
--   stats rows
--   By character                                                   per sec          total
--   one row per character: colour chip, name, per second, total, and a share bar under it
--   note (what the rows can't say)
--   key hints (keyboard), where the pad controls are
--
-- Fonts (1.0.6, docs/workstreams/meters.md "Fonts"): the TextBlocks keep the engine's Roboto, whose composite font
-- falls back to DroidSansFallback for kana and kanji, so Japanese draws (seen 2026-12-03: "セフィロスＶＲ" in the
-- subtitle). The game's own UI fonts are UEndFont bitmap fonts that only the game's EndTextBlock draws.
-- meters_font = game (or auto in a Japanese game) makes each text an EndTextBlock with the game's JP system font
-- instead: untested in the game (an EndTextBlock built at runtime drew nothing in 2026-11, perhaps for want of a font),
-- so off by default.
local M = {}

local WIDTH, PAD = 404, 18
local INNER = WIDTH - PAD * 2
local LABEL = { R = 0.68, G = 0.84, B = 0.95, A = 1 }
local WHITE = { R = 1, G = 1, B = 1, A = 1 }
local DIM = { R = 0.62, G = 0.70, B = 0.76, A = 1 }
local FAINT = { R = 0.45, G = 0.52, B = 0.58, A = 1 }
local TEAL = { R = 0.45, G = 0.90, B = 1.00, A = 1 }
local SHADOW = { R = 0, G = 0, B = 0, A = 0.6 }
local EDGE = { R = 0.8, G = 0.92, B = 1, A = 0.7 }
local GAUGE_BACK = { R = 0.04, G = 0.09, B = 0.14, A = 0.9 }
local SPRITES = "/Game/Menu/Resident/Texture/"
local VISIBLE, COLLAPSED = 3, 1                       -- ESlateVisibility: HitTestInvisible, Collapsed
local RIGHT = 2                                       -- ETextJustify
local TABS, STATS, ROWS = 3, 6, 5
local TAB_W = 96
local NAME_W, RATE_W, TOTAL_W = 150, 92, 110
-- The game's fonts (meters_font = game): UEndFont objects and the EndTextBlock that draws them. AllFonts_C holds one
-- EndTextBlock per font (Small, Normal, Large...) with the font set: the copy's template when it is loaded.
M.GAME_TEXT_CLASS = "/Script/EndGame.EndTextBlock"
M.GAME_FONT_DIR = "/Game/Menu/Resident/Font/JP/"
M.GAME_TEMPLATE = "/Game/Menu/Resident/System/AllFonts.AllFonts_C:WidgetTree.Normal"

local text_ok, words = pcall(require, "meters_text")
local view_ok, view_module = pcall(require, "meters_view")

local ui = nil

local function safe(f, ...)
    local ok, value = pcall(f, ...)
    if ok then return value end
    return nil
end
local function valid(object)
    return object ~= nil and safe(function() return object:IsValid() end) == true
end
local function find(path)
    local object = safe(StaticFindObject, path)
    return valid(object) and object or nil
end
-- Kept objects (crash-220). An object kept past one call is kept by its path and found again on each use, never as the
-- wrapper: UE4SS's IsValid reads the object first, so a kept wrapper whose object the game has freed (the panel, once a
-- level change has taken it off the screen and a garbage collection has run) crashes the game, and pcall can't catch
-- it. StaticFindObject finds only objects that still exist. Where the path doesn't lead back to the object (checked
-- when it is kept), the wrapper is kept as in 1.0.0.
local function keep(object)
    local name = safe(function() return object:GetFullName() end)
    local path = type(name) == "string" and name:match("^%S+ (/.+)$") or nil
    local back = path and safe(StaticFindObject, path)
    local here = safe(function() return object:GetAddress() end)
    if here and valid(back) and safe(function() return back:GetAddress() end) == here then return { path = path } end
    return { object = object }
end
local function kept(ref)
    if not ref then return nil end
    if ref.path then return find(ref.path) end
    return valid(ref.object) and ref.object or nil
end
local function sprite(name) return find(SPRITES .. name .. "." .. name) end

local function new_name(self, prefix)
    self.count = self.count + 1
    return FName("SimOverhaulMeters" .. prefix .. self.count)
end

local function add_image(self, resource, margin, tint)
    local image = StaticConstructObject(self.image_class, self.tree, new_name(self, "Image"))
    if resource then
        image:SetBrushResourceObject(resource)
        image.Brush.DrawAs = 1
        image.Brush.Margin = margin
    end
    image:SetColorAndOpacity(tint or WHITE)
    local slot = self.canvas:AddChildToCanvas(image)
    slot:SetAutoSize(false)
    return { widget = image, slot = slot, color = tint or WHITE }
end

-- A text in the game's own font, or nil (then the engine's).
local function add_game_text(self, size, color, justify)
    local fonts = self.game_fonts
    local font = size >= 24 and fonts.large or size >= 16 and fonts.normal or fonts.small
    local text = safe(function()
        if fonts.template then
            return StaticConstructObject(fonts.class, self.tree, new_name(self, "GameText"), 0, 0, false, false,
                fonts.template)
        end
        return StaticConstructObject(fonts.class, self.tree, new_name(self, "GameText"))
    end)
    if not valid(text) then return nil end
    local ok = pcall(function()
        text:SetFont(font)
        text:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
        text:SetShadowOffset({ X = 2, Y = 1 })
        text:SetShadowColorAndOpacity(SHADOW)
        if justify then text:SetJustification(justify) end
    end)
    if not ok then return nil end
    local slot = safe(function() return self.canvas:AddChildToCanvas(text) end)
    if not slot then return nil end
    slot:SetAutoSize(false)
    return { widget = text, slot = slot, color = color, game = true, size = size, justify = justify }
end

local function add_text(self, size, color, justify)
    if self.game_fonts then
        local made = add_game_text(self, size, color, justify)
        if made then return made end
        self.game_text_failed = (self.game_text_failed or 0) + 1
    end
    local text = StaticConstructObject(self.text_class, self.tree, new_name(self, "Text"))
    text.Font.Size = size
    text.Font.TypefaceFontName = FName("Regular")
    text:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    text:SetShadowOffset({ X = 2, Y = 1 })
    text:SetShadowColorAndOpacity(SHADOW)
    if justify then text:SetJustification(justify) end
    local slot = self.canvas:AddChildToCanvas(text)
    slot:SetAutoSize(false)
    return { widget = text, slot = slot, color = color, size = size, justify = justify }
end

-- The game's fonts for this panel, or nil: wanted with meters_font = game, or auto in a Japanese game.
local function game_fonts(settings)
    local mode = settings.font
    if not (mode == "game" or (mode == "auto" and text_ok and words.japanese())) then return nil end
    local function font(name) return find(M.GAME_FONT_DIR .. name .. "." .. name) end
    local fonts = { class = find(M.GAME_TEXT_CLASS), small = font("SystemFontSmall"), normal = font("SystemFontNormal"),
                    large = font("SystemFontLarge"), template = find(M.GAME_TEMPLATE) }
    if not (fonts.class and fonts.normal) then
        print("[SimOverhaulMeters] overlay: the game's fonts were not found, the engine's font instead\n")
        return nil
    end
    fonts.small, fonts.large = fonts.small or fonts.normal, fonts.large or fonts.normal
    return fonts
end

local function create(settings, world_object)
    local statics = find("/Script/Engine.Default__GameplayStatics")
    local library = find("/Script/UMG.Default__WidgetBlueprintLibrary")
    local widget_class = find("/Script/UMG.UserWidget")
    local text_class, image_class = find("/Script/UMG.TextBlock"), find("/Script/UMG.Image")
    if not (statics and library and widget_class and text_class and image_class) then return nil, "UMG classes not found" end
    local controller = safe(function() return statics:GetPlayerController(world_object, 0) end)
    if not valid(controller) then return nil, "no player controller" end
    local widget = safe(function() return library:Create(controller, widget_class, controller) end)
    if not valid(widget) then return nil, "Create failed" end

    local tree = StaticConstructObject(find("/Script/UMG.WidgetTree"), widget, FName("SimOverhaulMetersTree"))
    widget.WidgetTree = tree
    local canvas = StaticConstructObject(find("/Script/UMG.CanvasPanel"), tree, FName("SimOverhaulMetersCanvas"))
    tree.RootWidget = canvas
    local self = { widget = widget, tree = tree, canvas = canvas, text_class = text_class, image_class = image_class,
        x = settings.x, y = settings.y, count = 0, tabs = {}, stats = {}, rows = {}, game_fonts = game_fonts(settings) }

    -- Everything is made up front and collapsed when not needed. Drawn in this order, back to front.
    self.panel = add_image(self, sprite("U_Status_Base_01"), { Left = 0, Top = 0.3, Right = 0, Bottom = 0.3 },
        { R = 1, G = 1, B = 1, A = 0.95 })
    self.underline = add_image(self, nil, nil, TEAL)
    for i = 1, ROWS do
        self.rows[i] = { back = add_image(self, nil, nil, GAUGE_BACK), bar = add_image(self, nil, nil, WHITE),
            edge = add_image(self, nil, nil, EDGE), chip = add_image(self, nil, nil, WHITE),
            name = add_text(self, 15, WHITE), rate = add_text(self, 15, WHITE, RIGHT), total = add_text(self, 15, WHITE, RIGHT) }
    end
    for i = 1, TABS do self.tabs[i] = add_text(self, 16, DIM) end
    self.timer = add_text(self, 16, DIM, RIGHT)
    self.subtitle = add_text(self, 13, LABEL)
    self.wave = add_text(self, 13, DIM)
    self.unit = add_text(self, 14, LABEL)
    self.value = add_text(self, 30, WHITE, RIGHT)
    for i = 1, STATS do self.stats[i] = { label = add_text(self, 15, LABEL), value = add_text(self, 17, WHITE, RIGHT) } end
    self.head_name = add_text(self, 12, DIM)
    self.head_rate = add_text(self, 12, DIM, RIGHT)
    self.head_total = add_text(self, 12, DIM, RIGHT)
    self.note = add_text(self, 12, DIM)
    self.hint = add_text(self, 12, FAINT)
    self.pad_hint = add_text(self, 12, FAINT)
    -- The fonts were for making the texts only: nothing is kept past this call (crash-220).
    if self.game_fonts then
        print(string.format("[SimOverhaulMeters] overlay: the game's font%s, %d text(s) in the engine's font\n",
            self.game_fonts.template and " (AllFonts template)" or "", self.game_text_failed or 0))
    end
    self.game_fonts = nil
    widget:AddToViewport(1000)
    widget:SetVisibility(VISIBLE)
    return self
end

-- Each setter is a reflected call on the game thread, so only what changed is touched.
local function place(self, item, x, y, w, h)
    if item.x ~= x or item.y ~= y then
        item.slot:SetPosition({ X = self.x + x, Y = self.y + y })
        item.x, item.y = x, y
    end
    if item.w ~= w or item.h ~= h then
        item.slot:SetSize({ X = w, Y = h })
        item.w, item.h = w, h
    end
    if item.hidden ~= false then
        item.widget:SetVisibility(VISIBLE)
        item.hidden = false
    end
end

local function collapse(item)
    if item.hidden ~= true then
        item.widget:SetVisibility(COLLAPSED)
        item.hidden = true
    end
end

-- Other languages than English (view.squeeze): a text wider than its column is narrowed into it, down to
-- meters_view.SQUEEZE of its width (meters_view has already cut anything that would need more), from the side it is
-- justified to. English is never narrowed.
local function squeeze(item, value, w)
    local scale = 1
    local est = view_ok and view_module.panel_width(value, item.size or 15) or 0
    if est > w then scale = math.max(view_module.SQUEEZE, w / est) end
    if item.scale == scale or (item.scale == nil and scale == 1) then return end
    local ok = pcall(function()
        item.widget:SetRenderTransformPivot({ X = item.justify == RIGHT and 1 or 0, Y = 0.5 })
        item.widget:SetRenderScale({ X = scale, Y = 1 })
    end)
    item.scale = ok and scale or 1
end

local function text(self, item, value, x, y, w, h)
    if value == nil or value == "" then collapse(item); return end
    if item.shown ~= value then
        -- EndTextBlock:SetText takes a string; a plain TextBlock takes FText.
        if item.game then item.widget:SetText(value) else item.widget:SetText(FText(value)) end
        item.shown = value
    end
    place(self, item, x, y, w, h)
    if self.squeeze then squeeze(item, value, w) end
end

local function tint(item, color, is_text)
    if item.color ~= color then
        if is_text then item.widget:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
        else item.widget:SetColorAndOpacity(color) end
        item.color = color
    end
end

local function draw(self, view)
    self.squeeze = view.squeeze == true
    local y = 10
    for i = 1, TABS do
        local tab = view.tabs[i]
        tint(self.tabs[i], tab.current and WHITE or DIM, true)
        text(self, self.tabs[i], tab.text, PAD + (i - 1) * TAB_W, y, TAB_W - 6, 24)
        if tab.current then place(self, self.underline, PAD + (i - 1) * TAB_W, y + 24, 64, 2) end
    end
    text(self, self.timer, view.timer, WIDTH - PAD - 90, y, 90, 24)
    y = y + 32
    text(self, self.subtitle, view.subtitle, PAD, y, INNER, 20)
    y = y + 24
    if view.wave then
        text(self, self.wave, view.wave, PAD, y - 4, INNER, 20)
        y = y + 18
    else
        collapse(self.wave)
    end
    text(self, self.unit, view.unit, PAD, y + 13, INNER * 0.55, 22)
    text(self, self.value, view.value, PAD + INNER * 0.4, y, INNER * 0.6, 42)
    y = y + 46
    for i = 1, STATS do
        local stat, pair = view.stats[i], self.stats[i]
        if stat then
            text(self, pair.label, stat[1], PAD, y + 2, INNER * 0.68, 24)
            text(self, pair.value, stat[2], PAD + INNER * 0.4, y, INNER * 0.6, 24)
            y = y + 24
        else
            collapse(pair.label); collapse(pair.value)
        end
    end
    if #view.rows > 0 then
        y = y + 8
        local heads = view.heads or {}
        text(self, self.head_name, heads.name or "By character", PAD, y, NAME_W, 18)
        text(self, self.head_rate, heads.rate or "per sec", PAD + INNER - TOTAL_W - RATE_W, y, RATE_W, 18)
        text(self, self.head_total, heads.total or "total", PAD + INNER - TOTAL_W, y, TOTAL_W, 18)
        y = y + 20
    else
        collapse(self.head_name); collapse(self.head_rate); collapse(self.head_total)
    end
    for i = 1, ROWS do
        local row, item = view.rows[i], self.rows[i]
        if row then
            place(self, item.edge, PAD - 1, y + 6, 12, 12)
            tint(item.chip, row.color)
            place(self, item.chip, PAD, y + 7, 10, 10)
            text(self, item.name, row.label or row.name, PAD + 18, y, NAME_W, 22)
            text(self, item.rate, row.rate, PAD + INNER - TOTAL_W - RATE_W, y, RATE_W, 22)
            text(self, item.total, row.total, PAD + INNER - TOTAL_W, y, TOTAL_W, 22)
            place(self, item.back, PAD + 18, y + 23, INNER - 18, 4)
            local width = math.floor((INNER - 18) * math.max(0, math.min(1, row.share or 0)) + 0.5)
            if width >= 1 then
                tint(item.bar, row.color)
                place(self, item.bar, PAD + 18, y + 23, width, 4)
            else
                collapse(item.bar)
            end
            y = y + 30
        else
            for _, part in pairs({ item.back, item.bar, item.edge, item.chip, item.name, item.rate, item.total }) do collapse(part) end
        end
    end
    if view.note then
        y = y + 4
        text(self, self.note, view.note, PAD, y, INNER, 18)
        y = y + 18
    else
        collapse(self.note)
    end
    y = y + 8
    text(self, self.hint, view.hint, PAD, y, INNER, 18)
    y = y + 18
    text(self, self.pad_hint, view.pad_hint, PAD, y, INNER, 18)
    y = y + 18
    place(self, self.panel, 0, 0, WIDTH, y + 10)
end

-- Is the panel on screen now?
function M.shown() return ui ~= nil and not ui.hidden end

-- The panel's widget, found again (keep/kept); nil, and the panel forgotten, once it is gone. Its parts (the texts,
-- images and slots in ui) belong to it, so they are touched only in a call that has just found it.
local function current()
    if not ui then return nil end
    local widget = kept(ui.ref)
    if not widget then ui = nil; return nil end
    ui.widget = widget
    return widget
end

function M.show(view, settings, world_object)
    -- A level change takes the panel off the screen (and the next garbage collection frees it): make it again.
    local widget = current()
    if not (widget and safe(function() return widget:IsInViewport() end) == true) then
        local made, problem = create(settings, world_object)
        if not made then
            if M.last_error ~= problem then print("[SimOverhaulMeters] overlay: " .. tostring(problem) .. "\n") end
            M.last_error = problem
            return false
        end
        ui = made
        ui.ref = keep(ui.widget)
        print("[SimOverhaulMeters] overlay created, kept by " .. (ui.ref.path and "path" or "wrapper") .. "\n")
    end
    if ui.hidden then
        ui.widget:SetVisibility(VISIBLE)
        ui.hidden = false
    end
    draw(ui, view)
    return true
end

function M.hide()
    if not (ui and not ui.hidden) then return end
    local widget = current()
    if widget then
        widget:SetVisibility(COLLAPSED)
        ui.hidden = true
    end
end

return M
