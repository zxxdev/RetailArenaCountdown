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
    function region.SetTexture(r, path) r.texture = path end
    function region.SetScale(r, scale) r.scale = scale end
    function region.RegisterEvent(r, event) r.events[event] = true end
    function region.UnregisterEvent(r, event) r.events[event] = nil end
    function region.IsEventRegistered(r, event) return r.events[event] == true end
    function region.SetScript(r, name, handler) r.scripts[name] = handler end
    function region.EnableMouse(r, enabled) r.mouse = enabled end
    function region.SetPoint(r, ...) r.point = { ... } end
    -- Where a drag left it, in the frame's scaled pixels.
    function region.GetCenter(r) return r.centerX or 0, r.centerY or 0 end
    function region.CreateTexture()
        game.textures = game.textures + 1
        return newRegion(game)
    end
    -- The status bar and its text.
    function region.SetStatusBarColor(r, red, green, blue) r.color = { red, green, blue } end
    function region.SetMinMaxValues(r, min, max) r.min, r.max = min, max end
    function region.SetValue(r, value) r.value = value end
    function region.SetFormattedText(r, format, ...) r.text = format:format(...) end
    function region.CreateFontString()
        return newRegion(game)
    end
    for _, name in ipairs({
        "SetFrameStrata", "SetFrameLevel", "SetWidth", "SetHeight", "ClearAllPoints",
        "SetMovable", "SetClampedToScreen", "RegisterForDrag", "StartMoving", "StopMovingOrSizing",
        "SetStatusBarTexture", "SetAllPoints",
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
        assert.same({ "BOTTOM", _G.UIParent, "CENTER" }, { bar.point[1], bar.point[2], bar.point[3] })
        return bar.point[4] * bar.scale, bar.point[5] * bar.scale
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

    it("hides while the numbers are dragged and comes back at their new place", function()
        local game = setupGame()
        _G.UIParent.centerX, _G.UIParent.centerY = 960, 540
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local frame = game.addon.frame
        frame.scripts.OnDragStart(frame)
        assert.is_false(game.addon.bar.shown)
        frame.centerX, frame.centerY = (960 + 100) / 0.7, (540 + 200) / 0.7
        frame.scripts.OnDragStop(frame)
        assert.is_true(game.addon.bar.shown)
        local x, y = barBottom(game)
        assert.near(100, x, 1e-9)
        assert.near(200 + 73 + 12, y, 1e-9)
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

    it("/racd move shows 60 to drag, saves where it is left, and locks again", function()
        local game = setupGame()
        _G.UIParent.centerX, _G.UIParent.centerY = 960, 540
        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        local frame = game.addon.frame
        assert.is_true(game.visible())
        assert.is_true(frame.mouse)
        assert.same({ tens = IMAGES .. "6", ones = IMAGES .. "0" }, digits(game))

        -- Dropped 100 pixels right of and 200 above the centre of the screen,
        -- in the frame's own pixels at scale 0.7.
        frame.centerX, frame.centerY = (960 + 100) / 0.7, (540 + 200) / 0.7
        frame.scripts.OnDragStop(frame)
        assert.equal(100, game.addon.db.x)
        assert.equal(200, game.addon.db.y)

        _G.SlashCmdList.RETAILARENACOUNTDOWN("move")
        assert.is_false(game.visible())
        assert.is_false(frame.mouse)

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
        assert.is_false(game.addon.frame.mouse)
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
