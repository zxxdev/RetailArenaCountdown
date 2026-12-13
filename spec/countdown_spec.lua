-- RetailArenaCountdown with the game played by tables: frames and textures
-- remember what they were told, sounds are recorded, and each test drives the
-- arena by sending events and ticking the clock. The addon is loaded the way
-- the game loads it, with its private namespace. Run with `busted`.

local MEDIA = "Interface\\AddOns\\RetailArenaCountdown\\"
local IMAGES = MEDIA .. "Images\\"
local TICK = MEDIA .. "Sounds\\UI_BattlegroundCountdown_Timer.ogg"
local END = MEDIA .. "Sounds\\UI_BattlegroundCountdown_End.ogg"

local function newRegion(game)
    local region = { shown = false, events = {}, scripts = {} }
    function region.Show(r) r.shown = true end
    function region.Hide(r) r.shown = false end
    function region.IsShown(r) return r.shown end
    -- A path, or a solid colour: red, green, blue and alpha.
    function region.SetTexture(r, path, ...) r.texture, r.colour = path, { path, ... } end
    function region.SetScale(r, scale) r.scale = scale end
    function region.RegisterEvent(r, event) r.events[event] = true end
    function region.UnregisterEvent(r, event) r.events[event] = nil end
    function region.IsEventRegistered(r, event) return r.events[event] == true end
    function region.SetScript(r, name, handler) r.scripts[name] = handler end
    function region.EnableMouse(r, enabled) r.mouse = enabled end
    function region.SetPoint(r, ...) r.point = { ... } end
    function region.SetWidth(r, width) r.width = width end
    function region.SetHeight(r, height) r.height = height end
    function region.GetWidth(r) return r.width or 0 end
    function region.GetHeight(r) return r.height or 0 end
    function region.GetEffectiveScale(r) return r.scale or 1 end
    function region.SetHitRectInsets(r, ...) r.hitInsets = { ... } end
    -- Where a drag left it, in the frame's scaled pixels.
    function region.GetCenter(r) return r.centerX or 0, r.centerY or 0 end
    function region.CreateTexture()
        game.textures = game.textures + 1
        return newRegion(game)
    end
    -- The status bar, the slider and texts.
    function region.SetStatusBarColor(r, red, green, blue) r.color = { red, green, blue } end
    function region.SetMinMaxValues(r, min, max) r.min, r.max = min, max end
    function region.SetValue(r, value) -- the game tells the frame when its value changes
        local changed = r.value ~= value
        r.value = value
        if changed and r.scripts.OnValueChanged then
            r.scripts.OnValueChanged(r, value)
        end
    end
    function region.GetValue(r) return r.value end
    function region.SetFormattedText(r, format, ...) r.text = format:format(...) end
    function region.SetText(r, text) r.text = text end
    function region.GetText(r) return r.text end
    function region.GetStringWidth(r) return 6 * #tostring(r.text or "") end
    function region.GetStringHeight() return 12 end
    function region.CreateFontString()
        return newRegion(game)
    end
    -- Backdrops, buttons, check boxes and input boxes.
    function region.SetBackdropColor(r, ...) r.fill = { ... } end
    function region.SetBackdropBorderColor(r, ...) r.edge = { ... } end
    function region.SetAlpha(r, alpha) r.alpha = alpha end
    function region.SetChecked(r, checked) r.checked = checked and true or false end
    function region.GetChecked(r) return r.checked and 1 or nil end -- as 3.3.5a gives it
    function region.Enable(r) r.disabled = false end
    function region.Disable(r) r.disabled = true end
    function region.IsEnabled(r) return not r.disabled and 1 or nil end
    function region.EnableKeyboard(r, enabled) r.keyboard = enabled end
    function region.SetHighlightTexture(r) r.highlight = newRegion(game) end
    function region.GetHighlightTexture(r) return r.highlight end
    function region.GetThumbTexture(r)
        r.thumb = r.thumb or newRegion(game)
        return r.thumb
    end
    for _, name in ipairs({
        "SetFrameStrata", "SetFrameLevel", "ClearAllPoints",
        "SetMovable", "SetClampedToScreen", "RegisterForDrag", "StartMoving", "StopMovingOrSizing",
        "SetStatusBarTexture", "SetAllPoints", "SetOwner", "AddLine",
        "SetBackdrop", "SetOrientation", "SetThumbTexture", "SetValueStep", "SetTexCoord",
        "SetNormalTexture", "SetPushedTexture", "SetCheckedTexture",
        "SetNormalFontObject", "SetHighlightFontObject", "SetDisabledFontObject", "SetFontObject",
        "SetAutoFocus", "SetMaxLetters", "SetJustifyH", "SetTextInsets",
        "SetFocus", "ClearFocus", "HighlightText", "EnableMouseWheel",
    }) do
        region[name] = function() end
    end
    return region
end

--- A fresh fake game, the addon loaded and logged in.
local function setupGame(options)
    options = options or {}
    local game = { sounds = {}, printed = {}, instance = "none", frames = 0, textures = 0 }

    _G.UIParent = newRegion(game)
    _G.UIParent.width, _G.UIParent.height = 1024, 768
    _G.CreateFrame = function()
        game.frames = game.frames + 1
        return newRegion(game)
    end
    _G.PlaySoundFile = function(path) table.insert(game.sounds, path) end
    _G.UnitFactionGroup = function() return options.faction or "Horde" end
    _G.IsInInstance = function() return game.instance ~= "none", game.instance end
    _G.GetLocale = function() return options.locale or "enUS" end
    _G.UnitName = function() return options.character or "Alice" end
    _G.GetRealmName = function() return "Realm" end
    _G.print = function(text) table.insert(game.printed, text) end
    _G.SlashCmdList = {}
    _G.GameTooltip = newRegion(game)
    _G.GetCVar = function(name) return name == "gxResolution" and "1920x1080" or nil end
    -- The mouse and the keyboard, as each test sets them.
    game.cursorX, game.cursorY, game.time = 0, 0, 100
    _G.GetCursorPosition = function() return game.cursorX, game.cursorY end
    _G.IsMouseButtonDown = function() return game.mouseDown end
    _G.IsAltKeyDown = function() return game.alt end
    _G.IsShiftKeyDown = function() return game.shift end
    _G.MouseIsOver = function(frame) return frame == game.hover end
    _G.GetTime = function() return game.time end
    _G.RaidBossEmoteFrame = newRegion(game)
    _G.RaidBossEmoteFrame:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE")
    _G.LibStub = options.libStub
    _G.RetailArenaCountdownDB = options.saved

    local ns = {}
    assert(loadfile("Locales.lua"))("RetailArenaCountdown", ns)
    assert(loadfile("RetailArenaCountdown.lua"))("RetailArenaCountdown", ns)
    game.addon = ns
    game.fire = function(event, ...) ns.events.scripts.OnEvent(ns.events, event, ...) end
    game.fire("ADDON_LOADED", "SomeOtherAddon")
    game.fire("ADDON_LOADED", "RetailArenaCountdown")
    game.fire("PLAYER_LOGIN")

    game.enterArena = function()
        game.instance = "arena"
        game.fire("PLAYER_ENTERING_WORLD")
    end
    game.leaveArena = function()
        game.instance = "none"
        game.fire("PLAYER_ENTERING_WORLD")
    end
    -- One second passes.
    game.tick = function() ns.clock.scripts.OnUpdate(ns.clock, 1) end
    game.say = function(message) game.fire("CHAT_MSG_BG_SYSTEM_NEUTRAL", message) end
    game.visible = function() return ns.frame ~= nil and ns.frame.shown end
    -- Drags a piece's box with the left button, the cursor going (dx, dy)
    -- in one frame, and lets go. 1 is the numbers, 2 the bar.
    game.drag = function(index, dx, dy)
        local mover = ns.pieces[index].mover
        game.mouseDown = true
        mover.scripts.OnMouseDown(mover, "LeftButton")
        game.cursorX, game.cursorY = game.cursorX + dx, game.cursorY + dy
        ns.drag.scripts.OnUpdate(ns.drag)
        game.mouseDown = false
        mover.scripts.OnMouseUp(mover, "LeftButton")
    end
    return game
end

local function digits(game)
    local addon = game.addon
    return {
        tens = addon.tens.shown and addon.tens.texture or nil,
        ones = addon.ones.shown and addon.ones.texture or nil,
        single = addon.single.shown and addon.single.texture or nil,
    }
end

--- Enter an arena and start counting from `seconds`, as the game would.
local function countFrom(game, seconds)
    game.enterArena()
    game.addon.countdown = seconds
    game.addon.clock:Show()
end

describe("the countdown", function()
    it("starts from the game's message, in the client's language", function()
        local game = setupGame({ locale = "esES" })
        game.enterArena()
        game.say("¡Un minuto hasta que dé comienzo la batalla en arena!")
        assert.same({ tens = IMAGES .. "6", ones = IMAGES .. "0" }, digits(game))
        assert.is_true(game.addon.clock.shown)
    end)

    it("shows the number the moment the message arrives, not a second later", function()
        local game = setupGame()
        game.enterArena()
        game.say("Fifteen seconds until the Arena battle begins!")
        assert.same({ tens = IMAGES .. "1", ones = IMAGES .. "5" }, digits(game))
        game.tick()
        assert.same({ tens = IMAGES .. "1", ones = IMAGES .. "4" }, digits(game))
    end)

    it("uses the English messages for a language it does not know", function()
        local game = setupGame({ locale = "itIT" })
        game.enterArena()
        game.say("Thirty seconds until the Arena battle begins!")
        assert.same({ tens = IMAGES .. "3", ones = IMAGES .. "0" }, digits(game))
    end)

    it("shows both digits of 45, not an image called 4.5", function()
        local game = setupGame()
        countFrom(game, 45)
        game.tick()
        assert.same({ tens = IMAGES .. "4", ones = IMAGES .. "5" }, digits(game))
        assert.equal(0.7, game.addon.frame.scale)
    end)

    it("shows one digit below 10, at full size", function()
        local game = setupGame()
        countFrom(game, 7)
        game.tick()
        assert.same({ single = IMAGES .. "7" }, digits(game))
        assert.equal(1.0, game.addon.frame.scale)
    end)

    it("plays a sound at 10 and on every second from 9 to 1, and the closing one at 0", function()
        local game = setupGame()
        countFrom(game, 12)
        for _ = 12, 0, -1 do
            game.tick()
        end
        local expected = { TICK } -- 10
        for _ = 9, 1, -1 do
            table.insert(expected, TICK)
        end
        table.insert(expected, END) -- 0
        assert.same(expected, game.sounds)
    end)

    it("shows the player's faction crest when the gates open", function()
        local game = setupGame({ faction = "Alliance" })
        countFrom(game, 0)
        game.tick()
        assert.same({ single = IMAGES .. "Alliance" }, digits(game))
    end)

    it("ignores a second 'battle has begun' while the crest is up", function()
        local game = setupGame()
        game.enterArena()
        game.say("The Arena battle has begun!")
        assert.same({ single = IMAGES .. "Horde" }, digits(game))
        game.say("One minute until the Arena battle begins!")
        assert.same({ single = IMAGES .. "Horde" }, digits(game))
        assert.same({ END }, game.sounds)
    end)

    it("puts everything back once the crest has been shown", function()
        local game = setupGame()
        countFrom(game, 0)
        game.tick() -- crest
        game.tick() -- over
        assert.is_false(game.visible())
        assert.is_false(game.addon.clock.shown)
        assert.is_nil(game.addon.countdown)
        assert.is_nil(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        assert.is_true(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
    end)
end)

describe("the timer bar", function()
    --- Part of a second passes, without a tick.
    local function wait(game, seconds)
        game.addon.clock.scripts.OnUpdate(game.addon.clock, seconds)
    end

    it("starts full and red at one minute, with the time in minutes and seconds", function()
        local game = setupGame()
        game.enterArena()
        game.say("One minute until the Arena battle begins!")
        local bar = game.addon.bar
        assert.is_true(bar.shown)
        assert.same({ 1, 0, 0 }, bar.color)
        assert.equal(60, bar.max)
        assert.equal(60, bar.value)
        assert.equal("1:00", bar.text.text)
    end)

    it("runs smoothly between seconds and says the same as the big number", function()
        local game = setupGame()
        game.enterArena()
        game.say("One minute until the Arena battle begins!")
        game.tick() -- 59
        wait(game, 0.25)
        local bar = game.addon.bar
        assert.near(58.75, bar.value, 1e-9)
        assert.equal("0:59", bar.text.text)
        assert.same({ tens = IMAGES .. "5", ones = IMAGES .. "9" }, digits(game))
    end)

    it("stays a minute long when the game's message comes at 30 seconds", function()
        local game = setupGame()
        game.enterArena()
        game.say("Thirty seconds until the Arena battle begins!")
        assert.equal(60, game.addon.bar.max)
        assert.equal(30, game.addon.bar.value)
        assert.equal("0:30", game.addon.bar.text.text)
    end)

    it("goes away with the crest, when the gates open", function()
        local game = setupGame()
        game.enterArena()
        game.say("Fifteen seconds until the Arena battle begins!")
        for _ = 14, 1, -1 do
            game.tick()
        end
        assert.is_true(game.addon.bar.shown)
        assert.equal("0:01", game.addon.bar.text.text)
        game.tick() -- the crest
        assert.same({ single = IMAGES .. "Horde" }, digits(game))
        assert.is_false(game.addon.bar.shown)
    end)

    --- Where the bar's bottom is, in screen pixels from the centre.
    local function barBottom(game)
        local bar = game.addon.bar
        assert.same({ "CENTER", _G.UIParent, "CENTER" }, { bar.point[1], bar.point[2], bar.point[3] })
        return bar.point[4] * bar.scale, (bar.point[5] - 13 / 2) * bar.scale
    end

    it("sits 12 pixels over the drawing of a one-digit number, and stays put", function()
        local game = setupGame({ saved = { x = -40, y = 300 } })
        countFrom(game, 30)
        game.tick()
        -- The digits' drawing starts 73 pixels above their centre at size 256.
        local x, y = barBottom(game)
        assert.near(-40, x, 1e-9)
        assert.near(300 + 73 + 12, y, 1e-9)
        game.tick() -- 29: the numbers change size, the bar does not move
        assert.near(385, select(2, barBottom(game)), 1e-9)
    end)

    it("grows with the numbers, from 0.75 to 1.5 times", function()
        local game = setupGame({ saved = { size = 384 } })
        countFrom(game, 30)
        game.tick()
        assert.equal(1.5, game.addon.bar.scale)
        assert.near(128 + 384 * 73 / 256 + 12 * 1.5, select(2, barBottom(game)), 1e-9)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("size 512")
        assert.equal(1.5, game.addon.bar.scale)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("size 64")
        assert.equal(0.75, game.addon.bar.scale)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("size 256")
        assert.equal(1, game.addon.bar.scale)
    end)

    it("stays where it is when the numbers are moved, and keeps that place", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        game.drag(1, 100, -50)
        assert.equal(100, game.addon.db.x)
        assert.equal(78, game.addon.db.y)
        -- The bar keeps the place it had over the numbers, its centre rounded
        assert.is_true(game.addon.bar.shown)
        assert.equal(0, game.addon.db.barX)
        assert.equal(220, game.addon.db.barY) -- 128 + 73 + 12 + 13 / 2, rounded
        game.drag(1, -300, 0)
        assert.equal(-200, game.addon.db.x)
        assert.equal(0, game.addon.db.barX)

        -- Also in a countdown, at every size of the numbers
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        countFrom(game, 10)
        game.tick()
        game.tick()
        local x, y = barBottom(game)
        assert.near(0, x, 1e-9)
        assert.near(220 - 13 / 2, y, 1e-9)
    end)

    it("can be dragged on its own, and the numbers stay where they are", function()
        local game = setupGame({ saved = { size = 384 } }) -- bar at 1.5 times
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        game.drag(2, -320, -300)
        assert.equal(-320, game.addon.db.barX)
        -- From its centre over the numbers: 128 + 109.5 + 18 + 9.75, less 300
        assert.equal(-35, game.addon.db.barY)
        assert.equal(0, game.addon.db.x)
        assert.equal(128, game.addon.db.y)
        local x, y = barBottom(game)
        assert.near(-320, x, 1e-9)
        assert.near(-35 - 13 * 1.5 / 2, y, 1e-9)
    end)

    it("/racd bar reset puts it back over the numbers, where they are now", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        game.drag(2, 0, -400)
        game.drag(1, 64, 0)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar reset")
        assert.is_nil(game.addon.db.barX)
        assert.is_nil(game.addon.db.barY)
        local x, y = barBottom(game)
        assert.near(64, x, 1e-9)
        assert.near(128 + 73 + 12, y, 1e-9)
        -- Its box went along: 97.5 to the left of its centre, and 2 more
        assert.near(64 - 97.5 - 2, game.addon.pieces[2].mover.point[4], 1e-9)
    end)

    it("/racd move reset puts the numbers back and the bar over them", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        game.drag(2, 160, 0)
        game.drag(1, 0, -200)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move reset")
        assert.is_nil(game.addon.db.barX)
        assert.equal(0, game.addon.db.x)
        assert.equal(128, game.addon.db.y)
        local x, y = barBottom(game)
        assert.near(0, x, 1e-9)
        assert.near(128 + 73 + 12, y, 1e-9)
    end)

    it("a new profile without the bar hides the one on screen", function()
        local game = setupGame()
        countFrom(game, 30)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile NoBar")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile Default")
        game.tick()
        assert.is_true(game.addon.bar.shown)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile NoBar")
        assert.is_false(game.addon.bar.shown)
    end)

    it("shows full while moving the numbers, and hides when they are locked", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_true(game.addon.bar.shown)
        assert.equal("1:00", game.addon.bar.text.text)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_false(game.addon.bar.shown)
    end)

    it("/racd test fills it for 15 seconds", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("test")
        assert.equal(15, game.addon.bar.max)
        assert.equal("0:15", game.addon.bar.text.text)
    end)

    it("/racd bar off hides it at once and keeps the numbers; on brings it back", function()
        local game = setupGame()
        game.enterArena()
        game.say("Thirty seconds until the Arena battle begins!")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar off")
        assert.is_false(game.addon.db.bar)
        assert.is_false(game.addon.bar.shown)
        game.tick()
        assert.is_false(game.addon.bar.shown)
        assert.same({ tens = IMAGES .. "2", ones = IMAGES .. "9" }, digits(game))
        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar on")
        game.tick()
        assert.is_true(game.addon.bar.shown)
        assert.equal("0:28", game.addon.bar.text.text)
    end)

    it("is not created while it is off", function()
        local game = setupGame({ saved = { bar = false } })
        countFrom(game, 30)
        game.tick()
        assert.is_nil(game.addon.bar)
    end)

    it("hides with everything else when the addon is turned off", function()
        local game = setupGame()
        countFrom(game, 30)
        game.tick()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("off")
        assert.is_false(game.addon.bar.shown)
    end)
end)

describe("the arena", function()
    it("listens to the arena messages and silences boss emotes only inside an arena", function()
        local game = setupGame()
        assert.is_nil(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)

        game.enterArena()
        assert.is_true(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        assert.is_false(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))

        game.leaveArena()
        assert.is_nil(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        assert.is_true(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
    end)

    it("does not give boss emotes back if another addon had silenced them", function()
        local game = setupGame()
        _G.RaidBossEmoteFrame:UnregisterEvent("CHAT_MSG_RAID_BOSS_EMOTE")
        game.enterArena()
        game.leaveArena()
        assert.is_false(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
    end)

    it("gives boss emotes back as soon as the gates open, not when leaving", function()
        local game = setupGame()
        countFrom(game, 0)
        assert.is_false(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
        game.tick() -- crest
        game.tick() -- over, still in the arena
        assert.is_true(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
    end)

    it("leaves boss emotes alone if another addon turned them back on meanwhile", function()
        local game = setupGame()
        game.enterArena()
        local frame = _G.RaidBossEmoteFrame
        frame:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE") -- someone else
        local register = frame.RegisterEvent
        local calls = 0
        frame.RegisterEvent = function(...)
            calls = calls + 1
            return register(...)
        end
        game.leaveArena()
        assert.equal(0, calls)
        assert.is_true(frame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
    end)

    it("stops when an enemy is seen while time is left", function()
        local game = setupGame()
        countFrom(game, 20)
        game.tick()
        game.fire("ARENA_OPPONENT_UPDATE", "arena1", "seen")
        assert.is_nil(game.addon.countdown)
        assert.is_false(game.visible())
    end)

    it("keeps the crest when an enemy is seen at 0", function()
        local game = setupGame()
        countFrom(game, 0)
        game.fire("ARENA_OPPONENT_UPDATE", "arena1", "seen")
        assert.equal(0, game.addon.countdown)
    end)
end)

describe("light on the game", function()
    it("creates no display until the first countdown", function()
        local game = setupGame()
        game.enterArena()
        assert.is_nil(game.addon.frame)
        assert.equal(0, game.textures)
        game.say("Fifteen seconds until the Arena battle begins!")
        -- Three for the numbers, and the bar's background and border.
        assert.equal(5, game.textures)
    end)

    it("keeps only the player's language of the arena messages", function()
        local game = setupGame({ locale = "deDE" })
        assert.is_nil(game.addon.ARENA_MESSAGES)
        assert.equal("Der Arenakampf hat begonnen!", game.addon.messages[0])
    end)

    it("runs its clock only while a countdown is on screen", function()
        local game = setupGame()
        assert.is_false(game.addon.clock.shown)
        game.enterArena()
        assert.is_false(game.addon.clock.shown) -- in the arena, but no message yet
        game.say("Fifteen seconds until the Arena battle begins!")
        assert.is_true(game.addon.clock.shown)
    end)

    it("stops listening to load events once it has loaded, and never to queue updates", function()
        local game = setupGame()
        assert.is_nil(game.addon.events.events.ADDON_LOADED)
        assert.is_nil(game.addon.events.events.PLAYER_LOGIN)
        assert.is_nil(game.addon.events.events.UPDATE_BATTLEFIELD_STATUS)
    end)

    it("leaves nothing global except its saved settings and slash command", function()
        setupGame()
        assert.is_nil(rawget(_G, "RetailArenaCountdown"))
        assert.is_table(rawget(_G, "RetailArenaCountdownDB"))
    end)
end)

describe("Gladdy", function()
    it("its countdown never starts, and its saved settings are untouched", function()
        local started = false
        local module = {
            JOINED_ARENA = function() started = true end,
            TestOnce = function() started = true end,
        }
        local gladdy = { modules = { ["Arena Countdown"] = module }, db = { countdown = true } }
        local game = setupGame({
            libStub = function(name, silent)
                assert.equal("Gladdy", name)
                assert.is_true(silent)
                return gladdy
            end,
        })
        assert.is_true(module.silencedByRetailArenaCountdown)
        module.JOINED_ARENA(module)
        module.TestOnce(module)
        assert.is_false(started)
        assert.is_true(gladdy.db.countdown)
        assert.is_false(game.addon.SilenceGladdy()) -- only once
    end)

    it("is not needed", function()
        local game = setupGame({ libStub = nil })
        assert.is_false(game.addon.SilenceGladdy())
    end)
end)

describe("settings and commands", function()
    it("fills in the defaults and keeps what the player saved", function()
        local game = setupGame({ saved = { size = 128 } })
        assert.equal(128, game.addon.db.size)
        assert.is_true(game.addon.db.enabled)
        assert.is_true(game.addon.db.hideEmotes)
        assert.is_true(game.addon.db.sound)
        assert.equal(0, game.addon.db.x)
        assert.equal(128, game.addon.db.y)
    end)

    it("turns the account-wide settings of 1.0.0 into the Default profile", function()
        local game = setupGame({ saved = { size = 128, hideEmotes = false } })
        local saved = _G.RetailArenaCountdownDB
        assert.equal(128, saved.profiles.Default.size)
        assert.is_false(saved.profiles.Default.hideEmotes)
        assert.same({}, saved.characters)
        assert.is_nil(saved.size)
        assert.equal("Default", game.addon.ProfileName())
    end)

    it("every character shares Default until one picks a profile of its own", function()
        local alice = setupGame({ character = "Alice" })
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile char")
        assert.equal("Alice - Realm", alice.addon.ProfileName())
        _G.SlashCmdList.RETAILARENACOUNTDOWN("size 100")
        local saved = _G.RetailArenaCountdownDB
        assert.equal(100, saved.profiles["Alice - Realm"].size)
        assert.equal(256, saved.profiles.Default.size)

        local bob = setupGame({ character = "Bob", saved = saved })
        assert.equal("Default", bob.addon.ProfileName())
        assert.equal(256, bob.addon.db.size)

        local aliceAgain = setupGame({ character = "Alice", saved = saved })
        assert.equal(100, aliceAgain.addon.db.size)
    end)

    it("a named profile starts as a copy, keeps its case and can be shared", function()
        local alice = setupGame({ character = "Alice" })
        _G.SlashCmdList.RETAILARENACOUNTDOWN("size 300")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile Healer")
        assert.equal("Healer", alice.addon.ProfileName())
        assert.equal(300, alice.addon.db.size)
        assert.matches("new profile Healer", alice.printed[#alice.printed], 1, true)

        local bob = setupGame({ character = "Bob", saved = _G.RetailArenaCountdownDB })
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile healer")
        assert.equal("Healer", bob.addon.ProfileName())
        assert.equal(300, bob.addon.db.size)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile default")
        assert.equal("Default", bob.addon.ProfileName())
        assert.is_nil(_G.RetailArenaCountdownDB.characters["Bob - Realm"])
    end)

    it("switching profile applies it at once, even inside the arena", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile Off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile Default")
        game.enterArena()
        assert.is_true(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile off")
        assert.is_nil(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile default")
        assert.is_true(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
    end)

    it("deletes a profile nobody here uses, never Default or the one in use", function()
        local alice = setupGame({ character = "Alice" })
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile PvP")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile delete pvp")
        assert.matches("switch to another profile first", alice.printed[#alice.printed], 1, true)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile delete Default")
        assert.matches("cannot be deleted", alice.printed[#alice.printed], 1, true)

        local bob = setupGame({ character = "Bob", saved = _G.RetailArenaCountdownDB })
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile delete PvP")
        assert.matches("profile PvP deleted", bob.printed[#bob.printed], 1, true)
        local saved = _G.RetailArenaCountdownDB
        assert.is_nil(saved.profiles.PvP)
        assert.is_nil(saved.characters["Alice - Realm"]) -- back to Default
    end)

    it("/racd sound off keeps the numbers and the crest, without a sound", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("sound off")
        assert.is_false(game.addon.db.sound)
        countFrom(game, 2)
        for _ = 2, 0, -1 do
            game.tick()
        end
        assert.same({ single = IMAGES .. "Horde" }, digits(game))
        assert.same({}, game.sounds)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("sound on")
        assert.is_true(game.addon.db.sound)
    end)

    it("two digits, one digit and the crest share one centre, the saved one", function()
        local game = setupGame({ saved = { x = -40, y = 300 } })
        local function assertCentre(scale)
            local frame = game.addon.frame
            assert.equal(scale, frame.scale)
            assert.same({ "CENTER", _G.UIParent, "CENTER" }, { frame.point[1], frame.point[2], frame.point[3] })
            assert.near(-40, frame.point[4] * frame.scale, 1e-9)
            assert.near(300, frame.point[5] * frame.scale, 1e-9)
        end
        countFrom(game, 10)
        game.tick() -- 10: two digits
        assertCentre(0.7)
        game.tick() -- 9: one digit
        assertCentre(1.0)
        countFrom(game, 0)
        game.tick() -- the crest
        assertCentre(1.0)
    end)

    it("/racd move shows 60 and the bar, each with a box to drag, and locks again", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_true(game.visible())
        assert.same({ tens = IMAGES .. "6", ones = IMAGES .. "0" }, digits(game))
        local numbers, bar = game.addon.pieces[1].mover, game.addon.pieces[2].mover
        assert.is_true(numbers.shown)
        assert.is_true(bar.shown)
        assert.is_true(numbers.mouse)
        assert.is_nil(game.addon.frame.mouse) -- the numbers themselves never take the mouse
        assert.is_nil(game.addon.bar.mouse)

        game.drag(1, 96, 64)
        assert.equal(96, game.addon.db.x)
        assert.equal(192, game.addon.db.y)
        -- The frame follows: its offsets are counted at the two digits' scale
        local point = game.addon.frame.point
        assert.near(96, point[4] * 0.7, 1e-9)
        assert.near(192, point[5] * 0.7, 1e-9)

        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_false(game.visible())
        assert.is_false(numbers.shown)
        assert.is_false(bar.shown)
        assert.is_false(game.addon.toolbar.shown)

        _G.SlashCmdList.RETAILARENACOUNTDOWN("move reset")
        assert.equal(0, game.addon.db.x)
        assert.equal(128, game.addon.db.y)
    end)

    it("/racd move waits while a countdown is on screen, and a countdown ends it", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("test")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_falsy(game.addon.moving)
        assert.matches("try again after it", game.printed[#game.printed], 1, true)

        game.addon.StopCountdown()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_true(game.addon.moving)
        game.enterArena()
        game.say("Fifteen seconds until the Arena battle begins!")
        assert.is_false(game.addon.moving)
        assert.is_false(game.addon.pieces[1].mover.shown)
        assert.is_false(game.addon.toolbar.shown)
        assert.is_false(game.addon.grid.shown)
        assert.same({ tens = IMAGES .. "1", ones = IMAGES .. "5" }, digits(game))
    end)

    it("/racd test runs a 15-second countdown outside the arena", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("test")
        assert.same({ tens = IMAGES .. "1", ones = IMAGES .. "5" }, digits(game))
    end)

    it("/racd test while waiting in the arena still lets the real countdown come", function()
        local game = setupGame()
        game.enterArena()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("test")
        for _ = 1, 16 do
            game.tick() -- 14 down to the crest, then the test is over
        end
        assert.is_false(game.visible())
        assert.is_true(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        game.say("Thirty seconds until the Arena battle begins!")
        assert.same({ tens = IMAGES .. "3", ones = IMAGES .. "0" }, digits(game))
    end)

    it("/racd test does not cut a real countdown short", function()
        local game = setupGame()
        game.enterArena()
        game.say("Thirty seconds until the Arena battle begins!")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("test")
        assert.same({ tens = IMAGES .. "3", ones = IMAGES .. "0" }, digits(game))
    end)

    it("/racd on inside the arena starts listening again", function()
        local game = setupGame()
        game.enterArena()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("off")
        assert.is_nil(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("on")
        assert.is_true(game.addon.events.events.CHAT_MSG_BG_SYSTEM_NEUTRAL)
        game.say("Fifteen seconds until the Arena battle begins!")
        assert.is_true(game.visible())
    end)

    it("/racd size accepts 64 to 512 and refuses anything else", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("size 600")
        assert.equal(256, game.addon.db.size)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("  SIZE 128 ")
        assert.equal(128, game.addon.db.size)
    end)

    it("/racd emotes show never touches boss emotes, and gives them back at once", function()
        local game = setupGame()
        game.enterArena()
        assert.is_false(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
        _G.SlashCmdList.RETAILARENACOUNTDOWN("emotes show")
        assert.is_false(game.addon.db.hideEmotes)
        assert.is_true(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
        game.leaveArena()
        game.enterArena()
        assert.is_true(_G.RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE"))
        _G.SlashCmdList.RETAILARENACOUNTDOWN("emotes hide")
        assert.is_true(game.addon.db.hideEmotes)
    end)

    it("snaps the centre or an edge to the nearest line within 8 pixels, or leaves it", function()
        local snap = setupGame().addon.SnapAxis
        assert.same({ 96, 96 }, { snap(100, 10, 10, {}, 32) }) -- the centre to the grid
        assert.same({ 10, 0 }, { snap(13, 10, 10, { 0 }, nil) }) -- the bottom edge to a target
        assert.same({ 0, 0 }, { snap(5, 10, 10, { 0 }, nil) }) -- the centre wins a tie
        assert.same({ 50 }, { snap(50, 10, 10, { 0 }, nil) }) -- nothing within 8: where it is
    end)

    it("snaps while dragging, with a yellow guide on the line, and not with Alt held", function()
        local game = setupGame()
        _G.UIParent.width, _G.UIParent.height = 1024, 768
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local numbers = game.addon.pieces[1].mover
        -- Down 100 from 128 to 28: the nearest line is 32, 4 away
        game.mouseDown = true
        numbers.scripts.OnMouseDown(numbers, "LeftButton")
        game.cursorY = -100
        game.addon.drag.scripts.OnUpdate(game.addon.drag)
        assert.equal(0, game.addon.db.x) -- the middle of the screen
        assert.equal(32, game.addon.db.y)
        local guides = game.addon.guides
        assert.is_true(guides.vertical.shown)
        assert.is_true(guides.across.shown)
        assert.same({ 1, 0.82, 0, 0.9 }, guides.across.colour)
        game.mouseDown = false
        game.addon.drag.scripts.OnUpdate(game.addon.drag) -- let go outside the box
        assert.is_false(guides.vertical.shown)
        assert.is_false(game.addon.drag.shown)

        game.alt = true
        game.drag(1, 3, -100)
        assert.equal(3, game.addon.db.x)
        assert.equal(-68, game.addon.db.y)
        game.alt = false

        -- Without the grid only the middle, the edges and the bar are lines
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid off")
        game.drag(1, 0, 4) -- -64: 4 from the line at -64, but the grid is off
        assert.equal(-64, game.addon.db.y)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid on")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap off")
        game.drag(1, 0, 4)
        assert.equal(-60, game.addon.db.y)
    end)

    it("snaps a piece to the other one", function()
        local game = setupGame()
        _G.UIParent.width, _G.UIParent.height = 1024, 768
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        game.drag(2, 300, 0) -- the bar away to the right, its centre at 300
        assert.equal(300, game.addon.db.barX)
        game.drag(1, 295, 0) -- the numbers 5 short of the bar's centre: they meet it
        assert.equal(300, game.addon.db.x)
    end)

    it("draws the grid only while moving, from the centre out, over a dark veil, with a red cross", function()
        local game = setupGame()
        _G.UIParent.width, _G.UIParent.height = 1000, 600
        assert.is_nil(game.addon.grid) -- not created until /racd move
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local grid = game.addon.grid
        assert.is_true(grid.shown)
        -- Steps of 32 to 500 and 300 each way: 1 + 2 * 15 upright, 1 + 2 * 9 across
        assert.equal(31 + 19, grid.used)
        assert.same({ 0, 0, 0, 0.3 }, grid.veil.colour)
        -- One screen pixel at 1080 lines and scale 1 is 768 / 1080 units
        local pixel = 768 / 1080
        local centre, major = 0, 0
        for i = 1, grid.used do
            local line = grid.lines[i]
            assert.is_true(line.shown)
            local offset = line.point[4] + line.point[5]
            assert.near(0, offset / pixel - math.floor(offset / pixel + 0.5), 1e-9) -- on a whole pixel
            if line.colour[3] == 0.15 then
                centre = centre + 1
                assert.near(2 * pixel, line.width or line.height, 1e-9) -- twice the others
                assert.equal(0, offset) -- through the centre
            else
                assert.near(pixel, line.width or line.height, 1e-9)
                if line.colour[4] == 0.30 then
                    major = major + 1
                end
            end
        end
        assert.equal(2, centre)
        assert.equal(6 + 4, major) -- every fourth: 4, 8 and 12 upright, 4 and 8 across, each way

        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid 100") -- fewer lines, the rest hidden
        assert.equal(11 + 7, grid.used)
        assert.is_false(grid.lines[grid.used + 1].shown)

        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_false(grid.shown)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_false(grid.shown)
        assert.is_true(game.addon.db.snap) -- hiding the grid does not stop the snapping
    end)

    it("marks each piece with a blue box that lights up under the cursor and turns gold when picked", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local numbers = game.addon.pieces[1].mover
        -- Over the drawing of 60: 108, 79 and 72 of 256, at 0.7, and a margin
        assert.near(256 * 0.7 * 216 / 256 + 4, numbers.width, 1e-9)
        assert.near(256 * 0.7 * 151 / 256 + 2, numbers.height, 1e-9)
        assert.same({ 0.10, 0.45, 0.90, 0.30 }, numbers.fill)
        game.hover = numbers
        numbers.scripts.OnEnter(numbers)
        assert.same({ 0.10, 0.45, 0.90, 0.55 }, numbers.fill)
        assert.same({ 1, 1, 1, 1 }, numbers.edge)
        game.hover = nil
        numbers.scripts.OnLeave(numbers)
        assert.same({ 0.10, 0.45, 0.90, 0.30 }, numbers.fill)
        assert.equal("Countdown numbers", numbers.nameText.text)
        assert.is_false(numbers.coords.shown)

        numbers.scripts.OnMouseUp(numbers, "RightButton")
        assert.same({ 1, 0.82, 0, 1 }, numbers.edge)
        assert.is_true(numbers.coords.shown)
        assert.equal("X: 0   Y: 128", numbers.coords.text)
        numbers.scripts.OnMouseUp(numbers, "RightButton") -- again: let go of it
        assert.same({ 0.45, 0.75, 1, 0.95 }, numbers.edge)

        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar off")
        assert.is_false(game.addon.pieces[2].mover.shown)
        assert.is_false(game.addon.bar.shown)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar on")
        assert.is_true(game.addon.pieces[2].mover.shown)
        assert.is_true(game.addon.bar.shown)
    end)

    it("moves the selected piece with the arrow keys, by typing X and Y, and back with Default", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local toolbar = game.addon.toolbar
        assert.is_false(toolbar.keyboard) -- nothing selected: the keys stay with the game
        assert.is_true(toolbar.default.disabled)
        assert.equal("none (right-click a box)", toolbar.selName.text)

        local bar = game.addon.pieces[2].mover
        bar.scripts.OnMouseUp(bar, "RightButton")
        assert.is_true(toolbar.keyboard)
        assert.is_false(toolbar.default.disabled)
        assert.equal("Timer bar", toolbar.selName.text)
        assert.equal(0, toolbar.boxX.text)
        assert.equal(220, toolbar.boxY.text) -- 219.5, the centre over the numbers, rounded

        toolbar.scripts.OnKeyDown(toolbar, "UP")
        assert.equal(0, game.addon.db.barX)
        assert.equal(221, game.addon.db.barY)
        game.shift = true
        toolbar.scripts.OnKeyDown(toolbar, "LEFT")
        game.shift = false
        assert.equal(-10, game.addon.db.barX)

        toolbar.boxX:SetText("-200")
        toolbar.boxY:SetText("40")
        toolbar.boxX.scripts.OnEnterPressed(toolbar.boxX)
        assert.equal(-200, game.addon.db.barX)
        assert.equal(40, game.addon.db.barY)
        toolbar.boxY:SetText("not a number")
        toolbar.boxY.scripts.OnEnterPressed(toolbar.boxY)
        assert.equal(40, game.addon.db.barY) -- kept

        toolbar.default.scripts.OnClick(toolbar.default)
        assert.is_nil(game.addon.db.barX) -- over the numbers again

        toolbar.scripts.OnKeyDown(toolbar, "ESCAPE")
        assert.is_false(toolbar.keyboard)
        assert.equal("", toolbar.boxX.text)
    end)

    it("sets the grid size on a slider from 8 to 128, in steps of 8, along with /racd grid", function()
        local game = setupGame()
        _G.UIParent.width, _G.UIParent.height = 1000, 600
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local toolbar = game.addon.toolbar
        local slider = toolbar.slider
        assert.same({ 8, 128 }, { slider.min, slider.max })
        assert.equal(32, slider.value)
        assert.equal("32 px", toolbar.size.text)

        slider:SetValue(64) -- the player drags it
        assert.equal(64, game.addon.db.grid)
        assert.equal("64 px", toolbar.size.text)
        assert.equal(1 + 2 * 7 + 1 + 2 * 4, game.addon.grid.used) -- redrawn at once

        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid 20") -- any size the command takes
        assert.equal(20, slider.value)
        assert.equal("20 px", toolbar.size.text)
        assert.equal(20, game.addon.db.grid)

        -- The wheel: a step of 8 each way, within 8 and 128
        slider.scripts.OnMouseWheel(slider, 1)
        assert.equal(28, game.addon.db.grid)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid 124")
        slider.scripts.OnMouseWheel(slider, 1)
        assert.equal(128, game.addon.db.grid)

        -- Without the grid its size does nothing: dimmed and out of reach
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid off")
        assert.equal(0.4, slider.alpha)
        assert.is_false(slider.mouse)
        slider.scripts.OnMouseWheel(slider, -1)
        assert.equal(128, game.addon.db.grid)
        toolbar.gridCheck:SetChecked(true)
        toolbar.gridCheck.scripts.OnClick(toolbar.gridCheck)
        assert.equal(1, slider.alpha)
        assert.is_true(slider.mouse)
    end)

    it("turns the grid and the snapping on and off with its check boxes", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local toolbar = game.addon.toolbar
        assert.equal(1, toolbar.gridCheck:GetChecked())
        assert.equal(1, toolbar.snapCheck:GetChecked())
        toolbar.gridCheck:SetChecked(false)
        toolbar.gridCheck.scripts.OnClick(toolbar.gridCheck)
        assert.is_false(game.addon.db.showGrid)
        assert.is_false(game.addon.grid.shown)
        toolbar.snapCheck:SetChecked(false)
        toolbar.snapCheck.scripts.OnClick(toolbar.snapCheck)
        assert.is_false(game.addon.db.snap)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap on")
        assert.equal(1, toolbar.snapCheck:GetChecked())
    end)

    it("Done locks; Reset all needs a second click within 4 seconds", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("snap off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local toolbar = game.addon.toolbar
        game.drag(1, 50, 0)
        local reset = toolbar.reset
        reset.scripts.OnClick(reset)
        assert.equal(50, game.addon.db.x) -- not yet
        assert.matches("Click again", reset.text, 1, true)
        game.time = game.time + 5
        reset.scripts.OnUpdate(reset)
        assert.equal("Reset all", reset.text)
        reset.scripts.OnClick(reset)
        game.time = game.time + 1
        reset.scripts.OnClick(reset)
        assert.equal(0, game.addon.db.x)
        assert.is_nil(game.addon.db.barX)

        toolbar.done.scripts.OnClick(toolbar.done)
        assert.is_false(game.addon.moving)
        assert.is_false(toolbar.shown)
        assert.equal("locked, positions saved.", game.printed[#game.printed]:match(": (.*)$"))
    end)

    it("says what to drag, naming one box when the bar is off", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.matches("drag the blue boxes with the left button", game.printed[#game.printed], 1, true)
        assert.matches("to lock them.", game.printed[#game.printed], 1, true)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("bar off")
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.matches("drag the blue box with the left button", game.printed[#game.printed], 1, true)
        assert.matches("to lock it.", game.printed[#game.printed], 1, true)
        assert.is_false(game.addon.bar.shown) -- created by the first move, but off now
        assert.is_false(game.addon.pieces[2].mover.shown)
    end)

    it("/racd grid accepts 8 to 128 and refuses anything else", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid 4")
        assert.equal(32, game.addon.db.grid)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid 200")
        assert.equal(32, game.addon.db.grid)
        _G.SlashCmdList.RETAILARENACOUNTDOWN("grid 16")
        assert.equal(16, game.addon.db.grid)
    end)

    it("/racd profile delete without a name creates no profile called delete", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("profile delete")
        assert.matches("which one?", game.printed[#game.printed], 1, true)
        assert.is_nil(_G.RetailArenaCountdownDB.profiles.delete)
        assert.equal("Default", game.addon.ProfileName())
    end)

    it("loads damaged saved settings without breaking, keeping what is sound", function()
        local game = setupGame({
            character = "Alice",
            saved = {
                profiles = {
                    Default = 5,
                    PvP = true,
                    Healer = { size = "big", grid = 1000, sound = false, barX = 40 },
                    [7] = {},
                },
                characters = { ["Alice - Realm"] = "PvP", ["Bob - Realm"] = "Healer", ["Carol - Realm"] = 3 },
            },
        })
        local saved = _G.RetailArenaCountdownDB
        assert.is_table(saved.profiles.Default)
        assert.is_nil(saved.profiles.PvP)
        assert.is_nil(saved.profiles[7])
        assert.same({ ["Bob - Realm"] = "Healer" }, saved.characters)
        assert.equal("Default", game.addon.ProfileName())

        local bob = setupGame({ character = "Bob", saved = saved })
        assert.equal(256, bob.addon.db.size) -- not a number
        assert.equal(32, bob.addon.db.grid) -- out of range
        assert.is_false(bob.addon.db.sound) -- sound, kept
        assert.is_nil(bob.addon.db.barX) -- half a place: over the numbers

        local infinite = setupGame({ saved = { x = math.huge, y = -math.huge } })
        assert.equal(0, infinite.addon.db.x) -- infinity is not a place
        assert.equal(128, infinite.addon.db.y)
    end)

    it("keeps a typed or dragged place on the screen, so infinity is never saved", function()
        local game = setupGame()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local toolbar = game.addon.toolbar
        local numbers = game.addon.pieces[1].mover
        numbers.scripts.OnMouseUp(numbers, "RightButton")
        toolbar.boxX:SetText("1e999") -- infinity, in five letters
        toolbar.boxY:SetText("-99999")
        toolbar.boxX.scripts.OnEnterPressed(toolbar.boxX)
        assert.equal(512, game.addon.db.x) -- the edge of a 1024 x 768 screen
        assert.equal(-384, game.addon.db.y)
        game.drag(2, 5000, 0)
        assert.equal(512, game.addon.db.barX)
    end)

    it("loads a saved list of characters that is not a table", function()
        local game = setupGame({ saved = { profiles = { Default = {} }, characters = "oops" } })
        assert.same({}, _G.RetailArenaCountdownDB.characters)
        assert.equal("Default", game.addon.ProfileName())
    end)

    it("/racd off hides it and stops it showing", function()
        local game = setupGame()
        countFrom(game, 30)
        game.tick()
        _G.SlashCmdList.RETAILARENACOUNTDOWN("off")
        assert.is_false(game.addon.db.enabled)
        assert.is_false(game.visible())
        game.addon.countdown = 30
        game.tick()
        assert.is_false(game.visible())
    end)
end)
