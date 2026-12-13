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
/racd move     move the numbers and the bar, each on its own, over a grid,
               with a window for the grid and the snapping (see Move mode
               below); /racd move again, or Done, locks them
/racd move reset   both back to the default position, the bar over the numbers
/racd grid N   the grid's size in pixels, 8 to 128 (32 by default)
/racd grid on|off  draw the grid while moving, and snap to it
/racd snap on|off  snap while dragging
/racd sound on|off
/racd bar on|off   the red timer bar over the numbers
/racd bar reset    the bar back over the numbers, where they are now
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
local TWO_DIGITS = 0.7 -- the scale of two-digit numbers; one digit and the crest are 1
local SIZE_MIN, SIZE_MAX = 64, 512
local GRID_MIN, GRID_MAX = 8, 128
local floor = math.floor
local ceil = math.ceil
local abs = math.abs
local min, max = math.min, math.max
local PlaySoundFile = PlaySoundFile

-- Every image path, built once: digits 0-9 and the two crests.
local IMAGE = {}
for digit = 0, 9 do
    IMAGE[digit] = MEDIA .. "Images\\" .. digit
end
IMAGE.Alliance = MEDIA .. "Images\\Alliance"
IMAGE.Horde = MEDIA .. "Images\\Horde"

-- x and y: where the centre of the numbers is, in pixels from the centre of
-- the screen. The bar has no default place of its own: it sits over the
-- numbers until one of them is moved, and then barX and barY say where its
-- centre is.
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
    grid = 32,
    showGrid = true,
    snap = true,
}

local events = CreateFrame("Frame")
ns.events = events

-- Display ------------------------------------------------------------------

--- The bar grows with the numbers, from 0.75 to 1.5 times the casting bar,
--- so it neither shrinks to a sliver over big numbers nor dwarfs small ones.
local function barScale()
    return min(max(ns.db.size / 256, 0.75), 1.5)
end

--- Whether the bar has a place of its own, apart from the numbers.
local function barApart()
    return ns.db.barX ~= nil and ns.db.barY ~= nil
end

--- Where the centre of the bar goes, in pixels from the centre of the
--- screen: its own place once it has one; until then, over the numbers, its
--- bottom edge BAR_GAP pixels above the drawing of a one-digit number. That
--- depends only on the saved position and size, so it stays still while the
--- numbers change between two digits and one.
function ns.BarPosition()
    if barApart() then
        return ns.db.barX, ns.db.barY
    end
    return ns.db.x, ns.db.y + ns.db.size * DIGIT_TOP + (BAR_GAP + BAR_HEIGHT / 2) * barScale()
end

--- Puts the bar at its place and scale. Like the numbers, its offsets are
--- divided by its scale.
local function placeBar()
    local bar = ns.bar
    if not bar then
        return
    end
    local scale = barScale()
    local x, y = ns.BarPosition()
    bar:SetScale(scale)
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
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
        -- It never answers the mouse: move mode drags a box over it instead
        local frame = CreateFrame("Frame", nil, UIParent)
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
    place(frame, TWO_DIGITS)
end

-- Move mode ----------------------------------------------------------------
-- Each piece, the numbers and the bar, gets a blue box:
--   - drag it with the left button: it snaps as it goes to the grid, to the
--     middle and the edges of the screen and to the other piece, with a
--     yellow guide on the line it took; hold Alt not to snap;
--   - right-click selects it: then the arrow keys move it a pixel at a time
--     (Shift: 10), or its X and Y can be typed; Default puts it back.
-- X and Y are the centre of the piece, from the centre of the screen.
-- A window at the top holds the grid, its size, the snapping and the buttons.
-- Nothing of it exists until /racd move is first used.

local SNAP = 8      -- how near a line, in pixels, a piece has to come to snap to it
local GRID_STEP = 8 -- the size slider's step; /racd grid takes any number
-- The drawing of "60", as move mode shows it, from the centre of the numbers:
-- measured on the images, at size 256 the two digits reach 108 pixels to
-- each side, 79 up and 72 down, before the two digits' scale.
local DRAWN_SIDE, DRAWN_UP, DRAWN_DOWN = 108 / 256, 79 / 256, 72 / 256

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GRID_MINOR, GRID_MAJOR = { 1, 1, 1, 0.15 }, { 1, 1, 1, 0.30 }
local GRID_CENTRE = { 1, 0.15, 0.15, 0.85 } -- the red cross through the middle
local GUIDE = { 1, 0.82, 0, 0.9 }
local VEIL_ALPHA = 0.3 -- a dark veil under the lines, so they read on light ground too
local BOX = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 } -- 1 can vanish below scale 1
local FILL, FILL_HOVER = { 0.10, 0.45, 0.90, 0.30 }, { 0.10, 0.45, 0.90, 0.55 }
local FILL_SELECTED = { 0.10, 0.45, 0.90, 0.15 } -- nearly clear: what is placed shows through
local EDGE, EDGE_HOVER, EDGE_SELECTED = { 0.45, 0.75, 1, 0.95 }, { 1, 1, 1, 1 }, { 1, 0.82, 0, 1 }
local HELP = "Drag to move (hold Alt: no snapping). Right-click to select, then the arrow keys"
    .. " (Shift: 10 px) or type X / Y. Esc: deselect."

local selected -- the piece picked with the right button
local dragging -- the piece being dragged
local toolbar  -- the window, once created
local updateToolbar -- defined with the window

local function round(value)
    return floor(value + 0.5)
end

--- Where the bar is now, kept as its own place, so moving the numbers does
--- not take it along. Nothing to keep while the bar is off: turned on, it
--- shows over the numbers wherever they are by then.
local function keepBarWhereItIs()
    if ns.db.bar and not barApart() then
        local x, y = ns.BarPosition()
        ns.db.barX, ns.db.barY = round(x), round(y)
    end
end

--- The two pieces. Each says where its centre is, in pixels from the centre
--- of the screen, and how far its drawing reaches to the left, right, down
--- and up; and how to move it and put it back.
local PIECES = {
    {
        name = "Countdown numbers",
        shown = function()
            return true
        end,
        where = function()
            local k = ns.db.size * TWO_DIGITS
            return ns.db.x, ns.db.y, k * DRAWN_SIDE, k * DRAWN_SIDE, k * DRAWN_DOWN, k * DRAWN_UP
        end,
        moveTo = function(x, y)
            keepBarWhereItIs()
            ns.db.x, ns.db.y = x, y
            ns.ApplyLayout()
        end,
        default = function()
            keepBarWhereItIs()
            ns.db.x, ns.db.y = ns.DEFAULTS.x, ns.DEFAULTS.y
            ns.ApplyLayout()
        end,
    },
    {
        name = "Timer bar",
        shown = function()
            return ns.db.bar
        end,
        where = function()
            local x, y = ns.BarPosition()
            local scale = barScale()
            local side, half = BAR_WIDTH * scale / 2, BAR_HEIGHT * scale / 2
            return x, y, side, side, half, half
        end,
        moveTo = function(x, y)
            ns.db.barX, ns.db.barY = x, y
            placeBar()
        end,
        default = function() -- over the numbers, where they are now
            ns.db.barX, ns.db.barY = nil, nil
            placeBar()
        end,
    },
}
ns.pieces = PIECES

--- One pixel of the screen in `region`'s units. 3.3.5a does not snap lines
--- to pixels: a line one unit wide comes out one or two pixels wide, or not
--- at all, depending on the interface scale. The client draws 768 units of
--- height at scale 1, over the height of the resolution.
local function onePixel(region)
    local height = tonumber(((GetCVar("gxResolution")) or ""):match("x(%d+)"))
    local scale = region:GetEffectiveScale()
    if not height or height <= 0 or not scale or scale <= 0 then
        return 1
    end
    return 768 / (height * scale)
end

--- A line across the screen, `vertical` or not, `offset` units from its
--- centre, on a whole pixel so it stays crisp.
local function placeLine(texture, parent, vertical, offset, width)
    texture:ClearAllPoints()
    if vertical then
        texture:SetWidth(width)
        texture:SetPoint("TOP", parent, "TOP", offset, 0)
        texture:SetPoint("BOTTOM", parent, "BOTTOM", offset, 0)
    else
        texture:SetHeight(width)
        texture:SetPoint("LEFT", parent, "LEFT", 0, offset)
        texture:SetPoint("RIGHT", parent, "RIGHT", 0, offset)
    end
    texture:Show()
end

-- Grid ---------------------------------------------------------------------

--- Draws the grid over its dark veil: a line every `grid` pixels from the
--- centre of the screen out to its edges, every fourth one brighter, and the
--- two through the centre red and twice as wide. The lines are kept and
--- reused when the size changes.
function ns.LayoutGrid()
    local grid = ns.grid
    if not grid then
        return
    end
    local step = ns.db.grid
    local pixel = onePixel(grid)
    local used = 0
    for _, vertical in ipairs({ true, false }) do
        local half = (vertical and UIParent:GetWidth() or UIParent:GetHeight()) / 2
        local steps = floor(half / step)
        for i = -steps, steps do
            used = used + 1
            local texture = grid.lines[used]
            if not texture then
                texture = grid:CreateTexture(nil, "BORDER") -- over the veil
                grid.lines[used] = texture
            end
            local colour = (i == 0 and GRID_CENTRE) or (i % 4 == 0 and GRID_MAJOR) or GRID_MINOR
            texture:SetTexture(colour[1], colour[2], colour[3], colour[4])
            placeLine(texture, grid, vertical, round(i * step / pixel) * pixel, (i == 0 and 2 or 1) * pixel)
        end
    end
    for i = used + 1, #grid.lines do
        grid.lines[i]:Hide()
    end
    grid.used = used
end

--- Shows the grid while moving, if it is on. It sits under everything else
--- on the screen.
local function showGrid()
    if ns.moving and ns.db.showGrid then
        if not ns.grid then
            local grid = CreateFrame("Frame", nil, UIParent)
            grid:SetAllPoints(UIParent)
            grid:SetFrameStrata("BACKGROUND")
            grid:SetFrameLevel(0)
            grid.veil = grid:CreateTexture(nil, "BACKGROUND")
            grid.veil:SetAllPoints(grid)
            grid.veil:SetTexture(0, 0, 0, VEIL_ALPHA)
            grid.lines = {}
            ns.grid = grid
        end
        ns.LayoutGrid()
        ns.grid:Show()
    elseif ns.grid then
        ns.grid:Hide()
    end
end

--- The yellow guides: one up and down, one across, shown while a dragged
--- piece is caught on a line.
local function guides()
    if not ns.guides then
        local frame = CreateFrame("Frame", nil, UIParent)
        frame:SetAllPoints(UIParent)
        frame:SetFrameStrata("DIALOG")
        frame:SetFrameLevel(1)
        for _, key in ipairs({ "vertical", "across" }) do
            frame[key] = frame:CreateTexture(nil, "OVERLAY")
            frame[key]:SetTexture(GUIDE[1], GUIDE[2], GUIDE[3], GUIDE[4])
            frame[key]:Hide()
        end
        ns.guides = frame
    end
    return ns.guides
end

local function showGuide(texture, vertical, offset)
    if not offset then
        texture:Hide()
        return
    end
    local pixel = onePixel(ns.guides)
    placeLine(texture, ns.guides, vertical, round(offset / pixel) * pixel, 2 * pixel)
end

-- Snapping -----------------------------------------------------------------

--- `centre` moved so that the piece's centre or one of its two edges, `low`
--- below and `high` above it, lies on the nearest target or grid line within
--- SNAP pixels. Gives the new centre and the line it took, if any.
function ns.SnapAxis(centre, low, high, targets, gridSize)
    local best, line, bestDistance = centre, nil, SNAP + 0.01
    for _, offset in ipairs({ 0, -low, high }) do
        local edge = centre + offset
        for _, target in ipairs(targets) do
            local distance = abs(edge - target)
            if distance < bestDistance then
                best, line, bestDistance = target - offset, target, distance
            end
        end
        if gridSize then
            local nearest = round(edge / gridSize) * gridSize
            local distance = abs(edge - nearest)
            if distance < bestDistance then
                best, line, bestDistance = nearest - offset, nearest, distance
            end
        end
    end
    return best, line
end

--- What a dragged piece can snap to: the middle and edges of the screen, and
--- the centre and edges of the other piece if it shows.
local function targets(moving)
    local halfWidth, halfHeight = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    local xs, ys = { 0, -halfWidth, halfWidth }, { 0, -halfHeight, halfHeight }
    for _, piece in ipairs(PIECES) do
        if piece ~= moving and piece.shown() then
            local x, y, left, right, down, up = piece.where()
            xs[#xs + 1], xs[#xs + 2], xs[#xs + 3] = x, x - left, x + right
            ys[#ys + 1], ys[#ys + 2], ys[#ys + 3] = y, y - down, y + up
        end
    end
    return xs, ys
end

-- Boxes --------------------------------------------------------------------

local function paint(mover)
    local piece = mover.piece
    local fill, edge = FILL, EDGE
    if selected == piece or dragging == piece then
        fill, edge = FILL_SELECTED, EDGE_SELECTED
    elseif MouseIsOver(mover) then
        fill, edge = FILL_HOVER, EDGE_HOVER
    end
    mover:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
    mover:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
end

--- The name, and X and Y while selected or dragged, on a dark plate: inside
--- the box if it fits, above it if not.
local function placeTag(mover)
    local piece, name, coords, tag = mover.piece, mover.nameText, mover.coords, mover.tag
    local showCoords = selected == piece or dragging == piece
    if showCoords then
        local x, y = piece.where()
        coords:SetFormattedText("X: %d   Y: %d", round(x), round(y))
        coords:Show()
    else
        coords:Hide()
    end
    -- A fixed width while showing X and Y, so it does not shake while dragging
    local width = max(name:GetStringWidth() + 8, showCoords and 96 or 0)
    local height = name:GetStringHeight() + (showCoords and coords:GetStringHeight() + 2 or 0) + 4
    tag:SetWidth(width)
    tag:SetHeight(height)
    tag:ClearAllPoints()
    if mover:GetWidth() < width + 4 or mover:GetHeight() < height + 2 then
        tag:SetPoint("BOTTOM", mover, "TOP", 0, 3)
    else
        tag:SetPoint("CENTER", mover, "CENTER", 0, 0)
    end
end

local function refreshMover(piece)
    local mover = piece.mover
    if not mover then
        return
    end
    if not ns.moving or not piece.shown() then
        mover:Hide()
        return
    end
    local x, y, left, right, down, up = piece.where()
    mover:ClearAllPoints()
    mover:SetPoint("BOTTOMLEFT", UIParent, "CENTER", x - left - 2, y - down - 1)
    mover:SetWidth(left + right + 4)
    mover:SetHeight(down + up + 2)
    mover:Show()
    paint(mover)
    placeTag(mover)
end

local function refreshMovers()
    for _, piece in ipairs(PIECES) do
        refreshMover(piece)
    end
end
ns.RefreshMovers = refreshMovers

local function selectPiece(piece)
    selected = piece
    refreshMovers()
    updateToolbar()
end

--- Moves a piece, kept on the screen: a typed 99999, or 1e999 (infinity,
--- which the saved settings could not be read back with), stops at the edge.
local function moveTo(piece, x, y)
    local halfWidth, halfHeight = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    x = min(max(x, -halfWidth), halfWidth)
    y = min(max(y, -halfHeight), halfHeight)
    piece.moveTo(round(x), round(y))
    refreshMovers()
    updateToolbar()
end

local function moveBy(piece, dx, dy)
    local x, y = piece.where()
    moveTo(piece, x + dx, y + dy)
end

-- Dragging: by hand, not StartMoving, so the piece snaps while it follows
-- the cursor. The frame whose OnUpdate follows it is created on the first drag.
local drag

local function stopDrag()
    dragging = nil
    if drag then
        drag:Hide()
    end
    if ns.guides then
        ns.guides.vertical:Hide()
        ns.guides.across:Hide()
    end
    refreshMovers()
end

local function cursor()
    local scale = UIParent:GetEffectiveScale()
    local x, y = GetCursorPosition()
    return x / scale, y / scale
end

local function followCursor(self)
    local piece = dragging
    if not piece then
        self:Hide()
        return
    end
    if not IsMouseButtonDown("LeftButton") then -- let go outside the box
        stopDrag()
        return
    end
    local cursorX, cursorY = cursor()
    if cursorX == self.lastX and cursorY == self.lastY then
        return
    end
    self.lastX, self.lastY = cursorX, cursorY
    local x, y = self.startX + cursorX - self.cursorX, self.startY + cursorY - self.cursorY
    local lineX, lineY
    if ns.db.snap and not IsAltKeyDown() then
        local gridSize = ns.db.showGrid and ns.db.grid or nil
        x, lineX = ns.SnapAxis(x, self.left, self.right, self.xs, gridSize)
        y, lineY = ns.SnapAxis(y, self.down, self.up, self.ys, gridSize)
    end
    showGuide(ns.guides.vertical, true, lineX)
    showGuide(ns.guides.across, false, lineY)
    moveTo(piece, x, y)
end

local function startDrag(piece)
    if not drag then
        drag = CreateFrame("Frame")
        drag:SetScript("OnUpdate", followCursor)
        ns.drag = drag
    end
    guides()
    drag.startX, drag.startY, drag.left, drag.right, drag.down, drag.up = piece.where()
    drag.cursorX, drag.cursorY = cursor()
    drag.lastX, drag.lastY = nil, nil
    drag.xs, drag.ys = targets(piece)
    GameTooltip:Hide() -- it would cover the tag and the other piece
    dragging, selected = piece, piece
    drag:Show()
    refreshMovers()
    updateToolbar()
end

local function createMover(piece)
    local mover = CreateFrame("Frame", nil, UIParent)
    mover.piece = piece
    mover:SetFrameStrata("DIALOG")
    mover:SetFrameLevel(5)
    mover:SetBackdrop(BOX)
    mover:EnableMouse(true)
    mover:SetClampedToScreen(true)

    local tag = CreateFrame("Frame", nil, mover)
    local plate = tag:CreateTexture(nil, "BACKGROUND")
    plate:SetAllPoints(tag)
    plate:SetTexture(0, 0, 0, 0.65)
    local name = tag:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("TOP", tag, "TOP", 0, -2)
    name:SetText(piece.name)
    local coords = tag:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    coords:SetPoint("TOP", name, "BOTTOM", 0, -2)
    mover.tag, mover.nameText, mover.coords = tag, name, coords

    mover:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            startDrag(piece)
        end
    end)
    mover:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then
            stopDrag()
        elseif button == "RightButton" then
            selectPiece(selected ~= piece and piece or nil)
        end
    end)
    mover:SetScript("OnEnter", function(self)
        self:SetFrameLevel(15) -- in front of the other box
        paint(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(piece.name)
        GameTooltip:AddLine("Drag: move   Right-click: select", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("X / Y: center of the piece, from the center of the screen", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    mover:SetScript("OnLeave", function(self)
        self:SetFrameLevel(5)
        paint(self)
        GameTooltip:Hide()
    end)
    piece.mover = mover
end

-- The window ---------------------------------------------------------------
-- Built from the game's own textures, without templates: a template would
-- need a global name for its parts, and the addon keeps none but its saved
-- settings and slash command.

local function newText(parent, font, value)
    local fontString = parent:CreateFontString(nil, "OVERLAY", font)
    fontString:SetText(value)
    return fontString
end

local PANEL_BUTTON = "Interface\\Buttons\\UI-Panel-Button-"

local function buttonLook(button, state) -- Up, Down or Disabled
    for _, part in ipairs(button.parts) do
        part:SetTexture(PANEL_BUTTON .. state)
    end
end

--- A button as the game's panels draw theirs: the ends and the middle of its
--- image apart, so it can be any width without stretching the corners.
local function panelButton(parent, label, width, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetWidth(width)
    button:SetHeight(22)
    local left = button:CreateTexture(nil, "BACKGROUND")
    left:SetWidth(12)
    left:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
    left:SetTexCoord(0, 0.09375, 0, 0.6875)
    local right = button:CreateTexture(nil, "BACKGROUND")
    right:SetWidth(12)
    right:SetPoint("TOPRIGHT", button, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
    right:SetTexCoord(0.53125, 0.625, 0, 0.6875)
    local middle = button:CreateTexture(nil, "BACKGROUND")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    middle:SetTexCoord(0.09375, 0.53125, 0, 0.6875)
    button.parts = { left, middle, right }
    buttonLook(button, "Up")
    button:SetHighlightTexture(PANEL_BUTTON .. "Highlight", "ADD")
    button:GetHighlightTexture():SetTexCoord(0, 0.625, 0, 0.6875)
    button:SetNormalFontObject("GameFontNormal")
    button:SetHighlightFontObject("GameFontHighlight")
    button:SetDisabledFontObject("GameFontDisable")
    button:SetText(label)
    button:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then
            buttonLook(self, "Down")
        end
    end)
    button:SetScript("OnMouseUp", function(self)
        if self:IsEnabled() then
            buttonLook(self, "Up")
        end
    end)
    button:SetScript("OnClick", onClick)
    return button
end

local function enableButton(button, enabled)
    if enabled then
        button:Enable()
    else
        button:Disable()
    end
    buttonLook(button, enabled and "Up" or "Disabled")
end

--- A check box with its label, which answers the mouse too.
local function checkBox(parent, label, onClick)
    local check = CreateFrame("CheckButton", nil, parent)
    check:SetWidth(24)
    check:SetHeight(24)
    check:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    check:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    check:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check.label = newText(check, "GameFontNormalSmall", label) -- as the game's check boxes
    check.label:SetPoint("LEFT", check, "RIGHT", -2, 0)
    check:SetHitRectInsets(0, -check.label:GetStringWidth() - 4, 0, 0)
    check:SetScript("OnClick", function(self)
        onClick(self:GetChecked() and true or false) -- 3.3.5a gives 1 or nil
    end)
    return check
end

--- A box to type a number in, drawn as the game's input boxes: the ends and
--- the middle of their border image apart.
local function numberBox(parent)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetWidth(60)
    box:SetHeight(20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(6)
    box:SetJustifyH("CENTER")
    box:SetFontObject("ChatFontNormal")
    local border = "Interface\\Common\\Common-Input-Border"
    local left = box:CreateTexture(nil, "BACKGROUND")
    left:SetTexture(border)
    left:SetWidth(8)
    left:SetHeight(20)
    left:SetPoint("LEFT", box, "LEFT", -5, 0)
    left:SetTexCoord(0, 0.0625, 0, 0.625)
    local right = box:CreateTexture(nil, "BACKGROUND")
    right:SetTexture(border)
    right:SetWidth(8)
    right:SetHeight(20)
    right:SetPoint("RIGHT", box, "RIGHT", 0, 0)
    right:SetTexCoord(0.9375, 1, 0, 0.625)
    local middle = box:CreateTexture(nil, "BACKGROUND")
    middle:SetTexture(border)
    middle:SetHeight(20)
    middle:SetPoint("LEFT", left, "RIGHT", 0, 0)
    middle:SetPoint("RIGHT", right, "LEFT", 0, 0)
    middle:SetTexCoord(0.0625, 0.9375, 0, 0.625)
    return box
end

--- The grid's size on a slider, as the game's options draw theirs.
local function gridSlider(parent)
    local slider = CreateFrame("Slider", nil, parent)
    slider:SetOrientation("HORIZONTAL")
    slider:SetWidth(128)
    slider:SetHeight(17)
    slider:SetHitRectInsets(0, 0, -10, -10) -- easier to catch than its thin track
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:GetThumbTexture():SetWidth(32) -- the options' size, not the client's default
    slider:GetThumbTexture():SetHeight(32)
    slider:SetMinMaxValues(GRID_MIN, GRID_MAX)
    slider:SetValueStep(GRID_STEP)
    -- The wheel moves it a step at a time
    slider:EnableMouseWheel(true)
    slider:SetScript("OnMouseWheel", function(self, delta)
        if not ns.db.showGrid then
            return -- dimmed: see dimGridSize
        end
        self:SetValue(min(max(self:GetValue() + delta * GRID_STEP, GRID_MIN), GRID_MAX))
    end)
    return slider
end

--- The grid's size means nothing without the grid, not even for snapping:
--- dimmed and out of reach then, as X and Y are with nothing selected.
local function dimGridSize()
    local on = ns.db.showGrid
    for _, part in ipairs({ toolbar.sizeLabel, toolbar.slider, toolbar.size }) do
        part:SetAlpha(on and 1 or 0.4)
    end
    toolbar.slider:EnableMouse(on)
end

--- Puts the saved grid and snapping on the window's controls.
local function syncToolbar()
    if not toolbar then
        return
    end
    toolbar.title:SetText("RetailArenaCountdown: move mode  |cffffffff(" .. ns.ProfileName() .. ")|r")
    dimGridSize()
    toolbar.gridCheck:SetChecked(ns.db.showGrid)
    toolbar.snapCheck:SetChecked(ns.db.snap)
    toolbar.updating = true -- the slider would answer its own SetValue
    toolbar.slider:SetValue(ns.db.grid)
    toolbar.updating = false
    toolbar.size:SetText(ns.db.grid .. " px")
end

--- Moves the selected piece to the X and Y typed; a box left empty or not a
--- number keeps that coordinate.
local function readBoxes()
    if not selected then
        return
    end
    local x, y = selected.where()
    moveTo(selected, tonumber(toolbar.boxX:GetText()) or x, tonumber(toolbar.boxY:GetText()) or y)
end

function updateToolbar()
    if not toolbar then
        return
    end
    local active = selected ~= nil
    toolbar.selName:SetText(active and selected.name or "none (right-click a box)")
    for _, part in ipairs({ toolbar.boxX, toolbar.boxY, toolbar.labelX, toolbar.labelY }) do
        part:SetAlpha(active and 1 or 0.4)
    end
    toolbar.boxX:EnableMouse(active)
    toolbar.boxY:EnableMouse(active)
    enableButton(toolbar.default, active)
    if active then
        local x, y = selected.where()
        if not toolbar.boxX.focused then
            toolbar.boxX:SetText(round(x))
        end
        if not toolbar.boxY.focused then
            toolbar.boxY:SetText(round(y))
        end
    else
        toolbar.boxX:SetText("")
        toolbar.boxY:SetText("")
        toolbar.boxX:ClearFocus()
        toolbar.boxY:ClearFocus()
    end
    -- With a piece selected the window takes the keys, for the arrows
    toolbar:EnableKeyboard(active and ns.moving)
end

local function resetAll()
    for _, piece in ipairs(PIECES) do -- the numbers first: the bar then goes over them
        piece.default()
    end
    refreshMovers()
    updateToolbar()
end
ns.ResetPositions = resetAll

local function createToolbar()
    local frame = CreateFrame("Frame", nil, UIParent)
    toolbar = frame
    ns.toolbar = frame
    frame:SetWidth(400)
    frame:SetHeight(208)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -24)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 11, top = 11, bottom = 11 },
    })
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)

    frame.title = newText(frame, "GameFontNormal", "")
    frame.title:SetPoint("TOP", frame, "TOP", 0, -18)
    frame.title:SetWidth(352) -- a long profile name ends in "..." inside the window
    frame.title:SetHeight(14)

    -- Row 1: the grid, its size and the snapping
    frame.gridCheck = checkBox(frame, "Grid", function(checked)
        ns.db.showGrid = checked
        dimGridSize()
        showGrid()
    end)
    frame.gridCheck:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -38)
    frame.sizeLabel = newText(frame, "GameFontNormalSmall", "Size:")
    frame.sizeLabel:SetPoint("LEFT", frame.gridCheck, "RIGHT", 44, 1)
    frame.slider = gridSlider(frame)
    frame.slider:SetPoint("LEFT", frame.sizeLabel, "RIGHT", 8, 0)
    frame.slider:SetScript("OnValueChanged", function(_, value)
        if frame.updating then
            return
        end
        local step = min(max(round(value), GRID_MIN), GRID_MAX)
        if step ~= ns.db.grid then
            ns.db.grid = step
            frame.size:SetText(step .. " px")
            showGrid()
        end
    end)
    frame.size = newText(frame, "GameFontHighlightSmall", "")
    frame.size:SetPoint("LEFT", frame.slider, "RIGHT", 6, 0)
    frame.snapCheck = checkBox(frame, "Snap", function(checked)
        ns.db.snap = checked
    end)
    frame.snapCheck:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -70, -38)

    -- Row 2: what is selected
    local selLabel = newText(frame, "GameFontNormalSmall", "Selected:")
    selLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -72)
    frame.selName = newText(frame, "GameFontHighlightSmall", "")
    frame.selName:SetPoint("LEFT", selLabel, "RIGHT", 6, 0)

    -- Row 3: X and Y by hand, and Default
    frame.labelX = newText(frame, "GameFontNormalSmall", "X")
    frame.labelX:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -96)
    frame.boxX = numberBox(frame)
    frame.boxX:SetPoint("LEFT", frame.labelX, "RIGHT", 12, 0)
    frame.labelY = newText(frame, "GameFontNormalSmall", "Y")
    frame.labelY:SetPoint("LEFT", frame.boxX, "RIGHT", 18, 0)
    frame.boxY = numberBox(frame)
    frame.boxY:SetPoint("LEFT", frame.labelY, "RIGHT", 12, 0)
    frame.default = panelButton(frame, "Default", 110, function()
        if selected then
            selected.default()
            refreshMovers()
            updateToolbar()
        end
    end)
    frame.default:SetPoint("LEFT", frame.boxY, "RIGHT", 14, 0)
    for _, box in ipairs({ frame.boxX, frame.boxY }) do
        box:SetScript("OnEnterPressed", function(self)
            readBoxes()
            self:ClearFocus()
        end)
        box:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
            updateToolbar()
        end)
        box:SetScript("OnTabPressed", function(self)
            readBoxes()
            local other = self == frame.boxX and frame.boxY or frame.boxX
            other:SetFocus()
        end)
        box:SetScript("OnEditFocusGained", function(self)
            self.focused = true
            self:HighlightText()
        end)
        box:SetScript("OnEditFocusLost", function(self)
            self.focused = false
            self:HighlightText(0, 0)
        end)
    end

    -- Row 4: help
    local help = newText(frame, "GameFontHighlightSmall", HELP)
    help:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -128)
    help:SetPoint("RIGHT", frame, "RIGHT", -24, 0)
    help:SetJustifyH("LEFT")

    -- The buttons. Reset all asks for a second click within 4 seconds.
    frame.done = panelButton(frame, "Done", 140, function()
        ns.Command("move")
    end)
    frame.done:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -4, 16)
    local confirmUntil = 0
    frame.reset = panelButton(frame, "Reset all", 140, function(self)
        if GetTime() < confirmUntil then
            confirmUntil = 0
            self:SetText("Reset all")
            ns.Command("move reset")
        else
            confirmUntil = GetTime() + 4
            self:SetText("|cffff4040Click again|r") -- red: a warning
        end
    end)
    frame.reset:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 16)
    frame.reset:SetScript("OnUpdate", function(self)
        if confirmUntil > 0 and GetTime() >= confirmUntil then
            confirmUntil = 0
            self:SetText("Reset all")
        end
    end)

    frame:SetScript("OnKeyDown", function(_, key)
        if not selected then
            return
        end
        local step = IsShiftKeyDown() and 10 or 1
        if key == "UP" then
            moveBy(selected, 0, step)
        elseif key == "DOWN" then
            moveBy(selected, 0, -step)
        elseif key == "LEFT" then
            moveBy(selected, -step, 0)
        elseif key == "RIGHT" then
            moveBy(selected, step, 0)
        elseif key == "ESCAPE" then
            selectPiece(nil)
        end
    end)
    frame:Hide()
end

--- Brings the boxes, grid and window in line with the settings: after the
--- size, the grid, the snapping, the bar or the profile change.
function ns.RefreshMoveMode()
    if not ns.moving then
        return
    end
    showGrid()
    syncToolbar()
    refreshMovers()
    updateToolbar()
end

--- Shows or takes away everything of move mode but the numbers and the bar.
local function editMode(on)
    selected = nil
    stopDrag()
    if on then
        for _, piece in ipairs(PIECES) do
            if not piece.mover then
                createMover(piece)
            end
        end
        if not toolbar then
            createToolbar()
        end
        toolbar:Show()
        ns.RefreshMoveMode()
    else
        showGrid()
        refreshMovers()
        if toolbar then
            toolbar:EnableKeyboard(false)
            toolbar:Hide()
        end
    end
end

--- /racd move: while on, the numbers show 60 and the bar shows full, each
--- with its box to drag, over the grid; turned off, they are locked and
--- hidden again.
function ns.SetMoving(moving)
    ns.moving = moving
    if not moving and not ns.frame then
        return
    end
    local frame = display()
    if moving then
        showTwoDigits(frame, 60)
        frame:Show()
        if ns.db.bar then
            timerBar():Show()
            ns.UpdateBar(ARENA_SECONDS, ARENA_SECONDS)
        else
            hideBar()
        end
    else
        frame:Hide()
        hideBar()
    end
    editMode(moving)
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
--- one set of settings for the whole account: it becomes "Default". Anything
--- that is not in the shape the addon writes (a damaged or hand-edited file)
--- is dropped instead of breaking the addon: a profile that is not a table,
--- and a character pointing at a profile that does not exist, which then
--- uses "Default".
function ns.LoadSaved(saved)
    if type(saved) ~= "table" then
        saved = {}
    end
    if type(saved.profiles) ~= "table" then
        saved = { profiles = { [DEFAULT_PROFILE] = saved } }
    end
    if type(saved.characters) ~= "table" then
        saved.characters = {}
    end
    -- Setting a field that already exists to nil is allowed during pairs
    for name, profile in pairs(saved.profiles) do
        if type(name) ~= "string" or type(profile) ~= "table" then
            saved.profiles[name] = nil
        end
    end
    saved.profiles[DEFAULT_PROFILE] = saved.profiles[DEFAULT_PROFILE] or {}
    for character, name in pairs(saved.characters) do
        if type(name) ~= "string" or not saved.profiles[name] then
            saved.characters[character] = nil
        end
    end
    return saved
end

local function isNumber(value)
    -- NaN is not equal to itself; infinity would be saved as a value the
    -- game cannot read back, and every profile would be lost
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--- Fills in the defaults, and puts back the default of any setting of the
--- wrong type or out of its range. The bar's own place needs both numbers;
--- otherwise it sits over the numbers.
local function fillDefaults(profile)
    for key, value in pairs(ns.DEFAULTS) do
        if type(profile[key]) ~= type(value) or (type(value) == "number" and not isNumber(profile[key])) then
            profile[key] = value
        end
    end
    if profile.size < SIZE_MIN or profile.size > SIZE_MAX then
        profile.size = ns.DEFAULTS.size
    end
    if profile.grid < GRID_MIN or profile.grid > GRID_MAX then
        profile.grid = ns.DEFAULTS.grid
    end
    if not isNumber(profile.barX) or not isNumber(profile.barY) then
        profile.barX, profile.barY = nil, nil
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
    if not ns.db.bar then
        hideBar() -- the new profile has no bar: not even the one on screen
    end
    if ns.moving then
        ns.SetMoving(true) -- the new profile's grid and bar
    end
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
    if first:lower() == "delete" then
        if rest == "" then
            -- Not a profile called "delete": the name was left out
            say("which one? /racd profile delete <name>.")
            return
        end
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
        if size and size >= SIZE_MIN and size <= SIZE_MAX then
            ns.db.size = floor(size)
            ns.ApplyLayout()
            ns.RefreshMoveMode() -- the boxes follow the new size
            say("size set to " .. ns.db.size .. ".")
        else
            say("the size goes from 64 to 512, for example /racd size 256.")
        end
    elseif command == "move" and value == "reset" then
        ns.ResetPositions()
        say("back to the default position, the bar over the numbers.")
    elseif command == "move" then
        if ns.countdown then
            say("a countdown is on screen; try again after it.")
            return
        end
        ns.SetMoving(not ns.moving)
        if not ns.moving then
            say("locked, positions saved.")
            return
        end
        say("move mode on: drag the blue " .. (ns.db.bar and "boxes" or "box") .. " with the left button."
            .. " Click Done, or type /racd move again, to lock " .. (ns.db.bar and "them." or "it."))
    elseif command == "grid" and (value == "on" or value == "off") then
        ns.db.showGrid = value == "on"
        ns.RefreshMoveMode()
        say(ns.db.showGrid and "grid shown while moving." or "grid hidden; nothing snaps to it.")
    elseif command == "grid" then
        local step = tonumber(value)
        if step and step >= GRID_MIN and step <= GRID_MAX then
            ns.db.grid = floor(step)
            ns.RefreshMoveMode()
            say("grid size set to " .. ns.db.grid .. " pixels.")
        else
            say("the grid size goes from 8 to 128 pixels, for example /racd grid 32;"
                .. " /racd grid on|off shows or hides it.")
        end
    elseif command == "snap" and (value == "on" or value == "off") then
        ns.db.snap = value == "on"
        ns.RefreshMoveMode()
        say(ns.db.snap and "snapping on." or "snapping off: pieces stay where you leave them.")
    elseif command == "bar" and value == "reset" then
        ns.db.barX, ns.db.barY = nil, nil
        placeBar()
        ns.RefreshMoveMode()
        say("the bar is back over the numbers.")
    elseif command == "sound" and (value == "on" or value == "off") then
        ns.db.sound = value == "on"
        say(ns.db.sound and "sounds on." or "sounds off.")
    elseif command == "bar" and (value == "on" or value == "off") then
        ns.db.bar = value == "on"
        if ns.moving then
            ns.SetMoving(true) -- shows or takes away the bar and its box
        elseif not ns.db.bar then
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
            .. (barApart() and " (placed apart)" or "") .. ", grid " .. ns.db.grid .. " px "
            .. (ns.db.showGrid and "shown" or "hidden")
            .. ", snap " .. (ns.db.snap and "on" or "off")
            .. ", boss emotes " .. (ns.db.hideEmotes and "hidden during the countdown." or "always shown."))
        say("/racd test, /racd size 64-512, /racd move, /racd move reset, /racd grid 8-128|on|off, "
            .. "/racd snap on|off, /racd sound on|off, /racd bar on|off|reset, /racd on, /racd off, "
            .. "/racd emotes hide|show, /racd profile")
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
