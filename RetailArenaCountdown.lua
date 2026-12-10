--[[
RetailArenaCountdown, for the 3.3.5a client (Wrath of the Lich King).

The arena countdown as in the modern game: big numbers in the middle of the
screen from 60 seconds down with a red timer bar over them, a sound at 10 and
on every second from 9 to 1, and your faction's crest with a closing sound
when the gates open. It works
on its own: Gladdy is not needed. If Gladdy is loaded, its own countdown is
switched off so the two never show at once; Gladdy's saved settings are not
changed.

Built to cost as little as possible in the game:
  - The frame and its textures are only created the first time a countdown
    is shown: never entering an arena means they never exist.
  - The clock only runs while a countdown is on screen, about a minute per
    match; the rest of the time the addon does nothing at all.
  - Only the player's language of the arena messages is kept in memory.
  - Image paths are built once. Nothing global except the saved settings and
    the slash command.

Based on the arena countdown module of Gladdy (XiconQoo, DnB_Junkee, Knall,
Tsoukie), GPL-2.0. The number and crest images come from Gladdy; the sounds
are Blizzard's.

/racd          status and commands
/racd test     a 15-second countdown, to see it outside the arena
/racd size N   size in pixels, 64 to 512 (256 by default)
/racd move     drag it with the left button; /racd move again to lock it
/racd move reset   back to the default position
/racd sound on|off
/racd bar on|off   the red timer bar over the numbers
/racd on, /racd off
/racd emotes hide|show   hide the big boss emote text during the countdown
                         (the default), or never touch it
/racd profile   which profile this character uses; /racd profile char gives
               it one of its own, /racd profile <name> uses or creates one,
               /racd profile delete <name> deletes one. Every character
               shares "Default" until it picks another.
]]

local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\"
local SOUND_TICK = MEDIA .. "Sounds\\UI_BattlegroundCountdown_Timer.ogg"
local SOUND_END = MEDIA .. "Sounds\\UI_BattlegroundCountdown_End.ogg"
local TEST_SECONDS = 15
local ARENA_SECONDS = 60 -- the arena preparation: the bar starts full at 60
local BAR_WIDTH = 195    -- the casting bar's size, which its border is drawn for
local BAR_HEIGHT = 13
local BAR_GAP = 12       -- from the top of a one-digit number to the bar
-- Where a digit's drawing starts, from the centre of its image, as a part of
-- the image's size: the digits leave 55 to 63 transparent pixels of 256 at
-- the top, so their drawing starts 73 pixels above the centre.
local DIGIT_TOP = 73 / 256
local floor = math.floor
local ceil = math.ceil
local PlaySoundFile = PlaySoundFile

-- Every image path, built once: digits 0-9 and the two crests.
local IMAGE = {}
for digit = 0, 9 do
    IMAGE[digit] = MEDIA .. "Images\\" .. digit
end
IMAGE.Alliance = MEDIA .. "Images\\Alliance"
IMAGE.Horde = MEDIA .. "Images\\Horde"

-- x and y: where the centre of the numbers is, in pixels from the centre of
-- the screen.
ns.DEFAULTS = {
    enabled = true,
    size = 256,
    strata = "HIGH",
    level = 50,
    hideEmotes = true,
    sound = true,
    bar = true,
    x = 0,
    y = 128,
}

local events = CreateFrame("Frame")
ns.events = events

-- Display ------------------------------------------------------------------

--- Puts the bar centred over the numbers, BAR_GAP pixels above the drawing of
--- a one-digit number. It depends only on the saved position and size, so it
--- stays still while the numbers change between two digits and one. It grows
--- with the numbers, from 0.75 to 1.5 times the casting bar, so it neither
--- shrinks to a sliver over big numbers nor dwarfs small ones; like the
--- numbers, its offsets are divided by its scale.
local function placeBar()
    local bar = ns.bar
    if not bar then
        return
    end
    local scale = math.min(math.max(ns.db.size / 256, 0.75), 1.5)
    local y = ns.db.y + ns.db.size * DIGIT_TOP + BAR_GAP * scale
    bar:SetScale(scale)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", UIParent, "CENTER", ns.db.x / scale, y / scale)
end

local function hideBar()
    if ns.bar then
        ns.bar:Hide()
    end
end

--- Sets the frame's scale and puts it at the saved position. SetPoint counts
--- the offsets in the frame's own scaled pixels, so they are divided by the
--- scale: two digits (0.7) and one digit or the crest (1.0) share one centre.
local function place(frame, scale)
    ns.scale = scale
    frame:SetScale(scale)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", ns.db.x / scale, ns.db.y / scale)
    placeBar()
end

--- Size, layer and position, from the saved settings.
function ns.ApplyLayout()
    local frame = ns.frame
    if not frame then
        return -- not created yet: it will use the settings when it is
    end
    local size = ns.db.size
    local offset = size / 8 + size / 16
    frame:SetFrameStrata(ns.db.strata)
    frame:SetFrameLevel(ns.db.level)
    frame:SetWidth(size)
    frame:SetHeight(size)
    place(frame, ns.scale or 1.0)
    for _, texture in ipairs({ ns.tens, ns.ones, ns.single }) do
        texture:SetWidth(size)
        texture:SetHeight(size)
        texture:ClearAllPoints()
    end
    ns.tens:SetPoint("CENTER", frame, "CENTER", -offset, 0)
    ns.ones:SetPoint("CENTER", frame, "CENTER", offset, 0)
    ns.single:SetPoint("CENTER", frame, "CENTER", 0, 0)
    if ns.bar then
        ns.bar:SetFrameStrata(ns.db.strata)
        ns.bar:SetFrameLevel(ns.db.level)
    end
end

--- The frame in the middle of the screen, created the first time it is
--- needed: two textures for two-digit numbers and one for a single digit or
--- the crest.
local function display()
    if not ns.frame then
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:EnableMouse(false) -- only while /racd move is on
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        frame:RegisterForDrag("LeftButton")
        -- The bar does not follow while dragging: it hides, and comes back
        -- at its new place on the drop
        frame:SetScript("OnDragStart", function(self)
            hideBar()
            self:StartMoving()
        end)
        frame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            if ns.bar and ns.db.bar then
                ns.bar:Show()
            end
            -- GetCenter answers in the frame's scaled pixels, like SetPoint.
            local x, y = self:GetCenter()
            local screenX, screenY = UIParent:GetCenter()
            ns.db.x = floor(x * ns.scale - screenX + 0.5)
            ns.db.y = floor(y * ns.scale - screenY + 0.5)
            place(self, ns.scale)
        end)
        frame:Hide()
        ns.frame = frame
        ns.tens = frame:CreateTexture(nil, "OVERLAY")
        ns.ones = frame:CreateTexture(nil, "OVERLAY")
        ns.single = frame:CreateTexture(nil, "OVERLAY")
        ns.ApplyLayout()
    end
    return ns.frame
end

--- The red bar over the numbers, as the modern game shows the time left
--- before the gates open: the casting bar's size and border, filled red, and
--- the time left in the middle. Created the first time it is needed.
local function timerBar()
    if not ns.bar then
        local bar = CreateFrame("StatusBar", nil, UIParent)
        bar:SetWidth(BAR_WIDTH)
        bar:SetHeight(BAR_HEIGHT)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(1, 0, 0)
        bar:SetMinMaxValues(0, ARENA_SECONDS)
        bar:Hide()
        local background = bar:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints(bar)
        background:SetTexture(0, 0, 0, 0.5)
        local border = bar:CreateTexture(nil, "OVERLAY")
        border:SetTexture("Interface\\CastingBar\\UI-CastingBar-Border")
        border:SetWidth(256)
        border:SetHeight(64)
        border:SetPoint("TOP", bar, "TOP", 0, 28)
        -- Two pixels up: the digits sit low in their line, so a centred
        -- text looked under the middle of the bar in the game
        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        bar.text:SetPoint("CENTER", bar, "CENTER", 0, 2)
        bar:SetFrameStrata(ns.db.strata)
        bar:SetFrameLevel(ns.db.level)
        ns.bar = bar
        placeBar()
    end
    return ns.bar
end

--- Shows `left` seconds out of `total` on the bar, as minutes and seconds.
--- Rounded up, so it says the same as the big number.
function ns.UpdateBar(left, total)
    local bar = ns.bar
    if left < 0 then
        left = 0
    end
    if not total or total < left then
        total = left
    end
    bar:SetMinMaxValues(0, total > 0 and total or 1)
    bar:SetValue(left)
    local seconds = ceil(left)
    bar.text:SetFormattedText("%d:%02d", floor(seconds / 60), seconds % 60)
end

function ns.HideAll()
    if ns.frame then
        ns.frame:Hide()
    end
    hideBar()
end

--- Shows two digits, at their scale.
local function showTwoDigits(frame, count)
    -- The tens are rounded down: 45 / 10 is 4.5 in Lua, and an image called
    -- "4.5" does not exist.
    ns.single:Hide()
    ns.tens:SetTexture(IMAGE[floor(count / 10)])
    ns.ones:SetTexture(IMAGE[count % 10])
    ns.tens:Show()
    ns.ones:Show()
    place(frame, 0.7)
end

--- /racd move: while on, the display shows 60 and can be dragged with the
--- left button; turned off, it is locked and hidden again.
function ns.SetMoving(moving)
    ns.moving = moving
    if not moving and not ns.frame then
        return
    end
    local frame = display()
    frame:EnableMouse(moving)
    if moving then
        showTwoDigits(frame, 60)
        frame:Show()
        -- The bar too, full, so its place can be seen; it follows the numbers
        -- when they are dropped
        if ns.db.bar then
            timerBar():Show()
            ns.UpdateBar(ARENA_SECONDS, ARENA_SECONDS)
        end
    else
        frame:Hide()
        hideBar()
    end
end

local function play(sound)
    if ns.db.sound then
        PlaySoundFile(sound)
    end
end

-- Clock --------------------------------------------------------------------

-- A tick every second while a countdown is on screen. 3.3.5a has no
-- C_Timer, so it is an OnUpdate script that adds up the time between frames;
-- the frame is hidden, so the script does not run, the rest of the time.
local clock = CreateFrame("Frame")
clock:Hide()
local sinceLastTick = 0
clock:SetScript("OnUpdate", function(_, elapsed)
    sinceLastTick = sinceLastTick + elapsed
    if sinceLastTick >= 1 then
        sinceLastTick = sinceLastTick - 1
        ns.Tick()
    end
    -- The bar runs smoothly between ticks. After the tick that drew N,
    -- countdown is N - 1, so N - sinceLastTick seconds are left.
    if ns.bar and ns.bar:IsShown() and ns.countdown then
        ns.UpdateBar(ns.countdown + 1 - sinceLastTick, ns.total)
    end
end)
ns.clock = clock

--- Shows `seconds` at once and counts down from there, a tick a second.
--- `total` is the time a full bar stands for.
local function startCountdown(seconds, total)
    if ns.moving then
        ns.SetMoving(false) -- the countdown takes over the display
    end
    ns.countdown = seconds
    ns.total = total
    sinceLastTick = 0
    clock:Show()
    ns.Tick()
end

--- One second of the countdown: draws the number and plays its sound.
function ns.Tick()
    local count = ns.countdown
    if not ns.db.enabled or not count or count < 0 or count > 60 then
        -- Turned off, or the crest has been shown. A test only clears the
        -- screen; a real countdown that has ended means the match is on.
        if ns.testing then
            ns.StopCountdown()
        else
            ns.Reset()
        end
        return
    end

    local frame = display()
    if count >= 10 then
        showTwoDigits(frame, count)
        if count == 10 then
            play(SOUND_TICK)
        end
    else
        -- One digit, or the crest when the gates open.
        ns.tens:Hide()
        ns.ones:Hide()
        local image = IMAGE[count > 0 and count or UnitFactionGroup("player")]
        if image then
            ns.single:SetTexture(image)
            ns.single:Show()
        else
            ns.single:Hide()
        end
        place(frame, 1.0)
        play(count == 0 and SOUND_END or SOUND_TICK)
    end
    frame:Show()

    -- The bar, while there is time left; with the crest the gates are open
    if count > 0 and ns.db.bar then
        timerBar():Show()
        ns.UpdateBar(count, ns.total or count)
    else
        hideBar()
    end
    ns.countdown = count - 1
end

-- Arena --------------------------------------------------------------------

--- A system message during the arena preparation: if it is one of the
--- countdown messages, the countdown shows its number of seconds at once.
function ns.OnArenaMessage(message)
    if not message or (ns.countdown and ns.countdown < 0) then
        return -- "The battle has begun" again while the crest is up
    end
    for seconds, text in pairs(ns.messages) do
        if message:find(text, 1, true) then
            ns.testing = false -- the real countdown takes over from a test
            startCountdown(seconds, ARENA_SECONDS)
            return
        end
    end
end

-- The boss emote frame repeats the arena messages in big letters, over the
-- numbers. It is silenced from entering the arena until the gates open (or
-- the player leaves), and only if this addon is the one that silences it:
-- if it was already silent, or someone turns it back on meanwhile, it is
-- left alone. /racd emotes show turns this off.
local function silenceBossEmotes()
    if not RaidBossEmoteFrame or not ns.db.hideEmotes then
        return
    end
    -- If this client cannot tell, the frame is listening: that is the default.
    local listening = not RaidBossEmoteFrame.IsEventRegistered
        or RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE")
    if listening then
        RaidBossEmoteFrame:UnregisterEvent("CHAT_MSG_RAID_BOSS_EMOTE")
        ns.silencedEmotes = true
    end
end

local function restoreBossEmotes()
    if not ns.silencedEmotes then
        return
    end
    ns.silencedEmotes = false
    local listening = RaidBossEmoteFrame.IsEventRegistered
        and RaidBossEmoteFrame:IsEventRegistered("CHAT_MSG_RAID_BOSS_EMOTE")
    if not listening then
        RaidBossEmoteFrame:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE")
    end
end

--- Clears the screen and stops the clock, but keeps listening to the arena.
function ns.StopCountdown()
    clock:Hide()
    ns.countdown = nil
    ns.total = nil
    ns.testing = false
    ns.HideAll()
end

--- Stops the countdown and stops listening to the arena: the match is on,
--- the player left, or the addon was turned off.
function ns.Reset()
    if ns.moving then
        ns.SetMoving(false)
    end
    ns.StopCountdown()
    events:UnregisterEvent("CHAT_MSG_BG_SYSTEM_NEUTRAL")
    events:UnregisterEvent("ARENA_OPPONENT_UPDATE")
    restoreBossEmotes()
end

local function listenToArena()
    events:RegisterEvent("CHAT_MSG_BG_SYSTEM_NEUTRAL")
    events:RegisterEvent("ARENA_OPPONENT_UPDATE")
    silenceBossEmotes()
end

--- Called on every loading screen and zone change: listens for the arena
--- messages only inside an arena.
function ns.UpdateArenaState()
    local _, kind = IsInInstance()
    if kind == "arena" then
        if not ns.inArena then
            ns.inArena = true
            if ns.db.enabled then
                listenToArena()
            end
        end
    elseif ns.inArena then
        ns.inArena = false
        ns.Reset()
    end
end

-- Gladdy -------------------------------------------------------------------

--- If Gladdy is loaded, its countdown never starts: the two methods that
--- start it are replaced, in memory only, by ones that do nothing. Gladdy
--- looks its methods up by name each time, so this is enough, and its saved
--- settings stay as the player left them. Returns true if it did it.
function ns.SilenceGladdy()
    local Gladdy = LibStub and LibStub("Gladdy", true)
    local module = Gladdy and Gladdy.modules and Gladdy.modules["Arena Countdown"]
    if not module or module.silencedByRetailArenaCountdown then
        return false
    end
    local nothing = function() end
    module.JOINED_ARENA = nothing
    module.TestOnce = nothing
    module.silencedByRetailArenaCountdown = true
    return true
end

-- Profiles -----------------------------------------------------------------

-- RetailArenaCountdownDB holds every profile and which one each character
-- uses. A character that has not picked one shares "Default".
--   profiles   = { [name] = { enabled = true, size = 256, ... } }
--   characters = { ["Name - Realm"] = "profile name" }
local DEFAULT_PROFILE = "Default"

--- The saved settings in the shape of this version. Up to 1.0.0 there was
--- one set of settings for the whole account: it becomes "Default".
function ns.LoadSaved(saved)
    if type(saved) ~= "table" then
        saved = {}
    end
    if type(saved.profiles) ~= "table" then
        saved = { profiles = { [DEFAULT_PROFILE] = saved } }
    end
    saved.characters = saved.characters or {}
    saved.profiles[DEFAULT_PROFILE] = saved.profiles[DEFAULT_PROFILE] or {}
    return saved
end

local function fillDefaults(profile)
    for key, value in pairs(ns.DEFAULTS) do
        if profile[key] == nil then
            profile[key] = value
        end
    end
    return profile
end

--- The saved name of a profile, matched without minding upper and lower case.
local function findProfile(name)
    local lower = name:lower()
    for existing in pairs(ns.saved.profiles) do
        if existing:lower() == lower then
            return existing
        end
    end
    return nil
end

--- The profile this character uses.
function ns.ProfileName()
    local name = ns.character and ns.saved.characters[ns.character]
    if name and ns.saved.profiles[name] then
        return name
    end
    return DEFAULT_PROFILE
end

--- Makes this character's profile the settings in use, and applies them.
local function applyProfile()
    ns.db = fillDefaults(ns.saved.profiles[ns.ProfileName()])
    ns.ApplyLayout()
    if not ns.db.enabled then
        ns.Reset()
    elseif ns.inArena then
        listenToArena()
    end
end

--- This character uses the profile `name`. A new name starts as a copy of
--- the profile in use. Returns the profile's saved name and whether it is new.
function ns.UseProfile(name)
    local existing = findProfile(name)
    local created = existing == nil
    if created then
        local copy = {}
        for key, value in pairs(ns.db) do
            copy[key] = value
        end
        ns.saved.profiles[name] = copy
        existing = name
    end
    ns.saved.characters[ns.character] = existing ~= DEFAULT_PROFILE and existing or nil
    applyProfile()
    return existing, created
end

--- Deletes a profile that no character is using right now. Characters that
--- used it go back to "Default". Returns false and the reason if it cannot.
function ns.DeleteProfile(name)
    local existing = findProfile(name)
    if not existing then
        return false, "there is no profile called " .. name .. "."
    elseif existing == DEFAULT_PROFILE then
        return false, "the Default profile cannot be deleted."
    elseif existing == ns.ProfileName() then
        return false, "this character uses it; switch to another profile first."
    end
    ns.saved.profiles[existing] = nil
    for character, profile in pairs(ns.saved.characters) do
        if profile == existing then
            ns.saved.characters[character] = nil
        end
    end
    return true, existing
end

-- Commands -----------------------------------------------------------------

local function say(text)
    print("|cffffd100RetailArenaCountdown|r: " .. text)
end

local function profileCommand(argument)
    local first, rest = argument:match("^(%S*)%s*(.-)$")
    if first:lower() == "delete" and rest ~= "" then
        local deleted, result = ns.DeleteProfile(rest)
        say(deleted and ("profile " .. result .. " deleted.") or result)
    elseif argument ~= "" then
        local name = argument:lower() == "char" and ns.character or argument
        local used, created = ns.UseProfile(name)
        say((created and "new profile " or "profile ") .. used .. " for this character"
            .. (created and ", a copy of the one it had." or "."))
    else
        local names = {}
        for name in pairs(ns.saved.profiles) do
            names[#names + 1] = name
        end
        table.sort(names)
        say("this character uses the profile " .. ns.ProfileName() .. ". Profiles: "
            .. table.concat(names, ", ") .. ".")
        say("/racd profile char: one just for this character. /racd profile <name>: use one,"
            .. " or create it as a copy of this one. /racd profile delete <name>.")
    end
end

function ns.Command(input)
    local command, argument = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    local value = argument:lower()
    if command == "profile" then
        profileCommand(argument) -- profile names keep their upper case
    elseif command == "test" then
        if ns.countdown and not ns.testing then
            say("a real countdown is on screen; try again after it.")
            return
        end
        ns.testing = true
        startCountdown(TEST_SECONDS, TEST_SECONDS)
        say("test countdown started.")
    elseif command == "size" then
        local size = tonumber(value)
        if size and size >= 64 and size <= 512 then
            ns.db.size = floor(size)
            ns.ApplyLayout()
            say("size set to " .. ns.db.size .. ".")
        else
            say("the size goes from 64 to 512, for example /racd size 256.")
        end
    elseif command == "move" and value == "reset" then
        ns.db.x, ns.db.y = ns.DEFAULTS.x, ns.DEFAULTS.y
        ns.ApplyLayout()
        say("back to the default position.")
    elseif command == "move" then
        if ns.countdown then
            say("a countdown is on screen; try again after it.")
            return
        end
        ns.SetMoving(not ns.moving)
        say(ns.moving and "drag it with the left button, then type /racd move again to lock it."
            or "locked.")
    elseif command == "sound" and (value == "on" or value == "off") then
        ns.db.sound = value == "on"
        say(ns.db.sound and "sounds on." or "sounds off.")
    elseif command == "bar" and (value == "on" or value == "off") then
        ns.db.bar = value == "on"
        if not ns.db.bar then
            hideBar() -- at once; turned on, it shows from the next second
        end
        say(ns.db.bar and "timer bar on." or "timer bar off.")
    elseif command == "on" or command == "off" then
        local wasOn = ns.db.enabled
        ns.db.enabled = command == "on"
        if not ns.db.enabled then
            ns.Reset()
        elseif not wasOn and ns.inArena then
            listenToArena() -- turned on inside the arena: start listening now
        end
        say(ns.db.enabled and "on." or "off.")
    elseif command == "emotes" and (value == "hide" or value == "show") then
        ns.db.hideEmotes = value == "hide"
        if not ns.db.hideEmotes then
            restoreBossEmotes()
        elseif events:IsEventRegistered("CHAT_MSG_BG_SYSTEM_NEUTRAL") then
            silenceBossEmotes() -- still waiting for the gates: hide them now
        end
        say(ns.db.hideEmotes and "boss emotes hidden during the countdown." or "boss emotes always shown.")
    else
        say("profile " .. ns.ProfileName() .. ": " .. (ns.db.enabled and "on" or "off") .. ", size " .. ns.db.size
            .. ", sounds " .. (ns.db.sound and "on" or "off") .. ", timer bar " .. (ns.db.bar and "on" or "off")
            .. ", boss emotes " .. (ns.db.hideEmotes and "hidden during the countdown." or "always shown."))
        say("/racd test, /racd size 64-512, /racd move, /racd move reset, /racd sound on|off, "
            .. "/racd bar on|off, /racd on, /racd off, /racd emotes hide|show, /racd profile")
    end
end

SLASH_RETAILARENACOUNTDOWN1 = "/racd"
SLASH_RETAILARENACOUNTDOWN2 = "/retailarenacountdown"
SlashCmdList.RETAILARENACOUNTDOWN = ns.Command

-- Events -------------------------------------------------------------------

events:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "CHAT_MSG_BG_SYSTEM_NEUTRAL" then
        ns.OnArenaMessage(arg1)
    elseif event == "ARENA_OPPONENT_UPDATE" then
        -- An enemy seen while time is left means the match is already on.
        if arg2 == "seen" and ns.countdown and ns.countdown > 0 then
            ns.Reset()
        end
    elseif event == "ADDON_LOADED" then
        if arg1 ~= ADDON then
            return
        end
        self:UnregisterEvent(event)
        ns.saved = ns.LoadSaved(RetailArenaCountdownDB)
        RetailArenaCountdownDB = ns.saved
        -- "Default" until login, when the character's name is surely known.
        ns.db = fillDefaults(ns.saved.profiles[DEFAULT_PROFILE])
        -- Keep only this language; the others are freed.
        local all = ns.ARENA_MESSAGES
        ns.messages = all[GetLocale()] or all["default"]
        ns.ARENA_MESSAGES = nil
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        ns.character = UnitName("player") .. " - " .. GetRealmName()
        ns.db = fillDefaults(ns.saved.profiles[ns.ProfileName()])
        ns.ApplyLayout()
        ns.SilenceGladdy()
    else
        ns.UpdateArenaState()
    end
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
