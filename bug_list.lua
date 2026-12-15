-- Styling and interaction for the Bugzilla OSD.
-- Keep this file ASCII-only: Rainmeter Lua receives data as ANSI, so non-ASCII
-- literals stored as UTF-8 would render as mojibake. Display text (including
-- Chinese header/error text) is supplied by the Python data source.

local lastRaw = nil
local maxRows = 8
local changedRows = {}
local baseColors = {}
local rowUrls = {}
local hasBlink = false
local flashOn = false

local function numVar(name, fallback)
    local value = tonumber(SKIN:GetVariable(name))
    if value == nil then
        return fallback
    end
    return value
end

function readCache()
    local path = SKIN:GetVariable("CacheFile")
    if path == nil or path == "" then
        return nil
    end
    local ok, handle = pcall(io.open, path, "r")
    if not ok or handle == nil then
        return nil
    end
    local okRead, content = pcall(handle.read, handle, "*a")
    handle:close()
    if not okRead then
        return nil
    end
    return content
end

local function normalize(raw)
    if raw == nil then
        return ""
    end
    raw = string.gsub(raw, "^\239\187\191", "")
    raw = string.gsub(raw, "\r\n", "\n")
    raw = string.gsub(raw, "\r", "\n")
    raw = string.gsub(raw, "^%s+", "")
    raw = string.gsub(raw, "%s+$", "")
    return raw
end

local function getRaw()
    local raw = SKIN:GetMeasure("MeasureBugList"):GetStringValue()
    if raw == nil or raw == "" then
        raw = readCache()
    end
    return normalize(raw)
end

local function rowsTop()
    return numVar("HeaderY", 11) + numVar("HeaderHeight", 25) + 4
end

function renderRow(index, line)
    -- Python output format: <url>|<display text>; a leading "!" marks a changed row.
    local url, text = string.match(line, "^([^|]+)|(.*)$")
    if text == nil then
        url, text = nil, line
    end

    local changed = false
    if string.sub(text, 1, 1) == "!" then
        changed = true
        text = string.sub(text, 2)
    end
    changedRows[index] = changed
    rowUrls[index] = url

    local meter = "MeterBug" .. index
    local width = numVar("Width", 500)
    local padding = numVar("Padding", 14)
    local color = getColor(text)
    baseColors[index] = color

    SKIN:Bang("!SetOption", meter, "X", tostring(padding))
    SKIN:Bang("!SetOption", meter, "W", tostring(width - 2 * padding))
    SKIN:Bang("!SetOption", meter, "Y", tostring(rowsTop() + (index - 1) * numVar("RowHeight", 25)))
    SKIN:Bang("!SetOption", meter, "FontColor", color)
    SKIN:Bang("!SetOption", meter, "FontWeight", "400")
    SKIN:Bang("!SetOption", meter, "Text", "- " .. text)
    SKIN:Bang("!SetOption", meter, "ToolTipText", text)

    local action = '[!CommandMeasure MeasureLua "StopBlink(' .. index .. ')"]'
    if url and url ~= "" then
        action = '["' .. url .. '"]' .. action
    end
    SKIN:Bang("!SetOption", meter, "LeftMouseUpAction", action)
    SKIN:Bang("!UpdateMeter", meter)
    SKIN:Bang("!ShowMeter", meter)
end

function applyFlash()
    local gray = SKIN:GetVariable("ColorFlash")
    for i = 1, maxRows do
        if changedRows[i] then
            SKIN:Bang("!SetOption", "MeterBug" .. i, "FontColor",
                flashOn and gray or baseColors[i])
        end
    end
end

function StopBlink(index)
    if rowUrls[index] then
        ackUrl(rowUrls[index])
    end
    changedRows[index] = nil
    if baseColors[index] ~= nil then
        SKIN:Bang("!SetOption", "MeterBug" .. index, "FontColor", baseColors[index])
    end
    hasBlink = false
    for i = 1, maxRows do
        if changedRows[i] then
            hasBlink = true
            break
        end
    end
    if not hasBlink then
        flashOn = false
    end
    SKIN:Bang("!Redraw")
end

function ackUrl(url)
    local path = SKIN:GetVariable("AckFile")
    if path == nil or path == "" then
        return
    end
    local handle = io.open(path, "a")
    if handle then
        handle:write(url .. "\n")
        handle:close()
    end
end

local function renderHeader(title, rows)
    local width = numVar("Width", 500)
    local padding = numVar("Padding", 14)
    local text = title
    if text == nil or text == "" then
        text = "Bugzilla / " .. tostring(rows) .. " active"
    end
    SKIN:Bang("!SetOption", "MeterHeader", "X", tostring(padding))
    SKIN:Bang("!SetOption", "MeterHeader", "W", tostring(width - 2 * padding))
    SKIN:Bang("!SetOption", "MeterHeader", "Y", tostring(numVar("HeaderY", 11)))
    SKIN:Bang("!SetOption", "MeterHeader", "Text", text)
    SKIN:Bang("!UpdateMeter", "MeterHeader")
end

local function renderStatus(stamp, errs, wFailed, rows)
    local meter = "MeterStatus"
    local width = numVar("Width", 500)
    local padding = numVar("Padding", 14)
    local show = (errs ~= nil and errs ~= "")
    local statusY = rowsTop() + rows * numVar("RowHeight", 25)
    if show then
        local label = tostring(wFailed or "") .. " " .. errs
        if stamp and stamp ~= "" then
            label = stamp .. " | " .. label
        end
        SKIN:Bang("!SetOption", meter, "X", tostring(padding))
        SKIN:Bang("!SetOption", meter, "W", tostring(width - 2 * padding))
        SKIN:Bang("!SetOption", meter, "Y", tostring(statusY))
        SKIN:Bang("!SetOption", meter, "Text", label)
        SKIN:Bang("!SetOption", meter, "FontColor", SKIN:GetVariable("ColorError"))
        SKIN:Bang("!UpdateMeter", meter)
        SKIN:Bang("!ShowMeter", meter)
        return statusY + numVar("ErrorHeight", 22)
    end
    SKIN:Bang("!SetOption", meter, "Y", "0")
    SKIN:Bang("!HideMeter", meter)
    return statusY
end

local function drawBackground(bottomY)
    local width = numVar("Width", 500)
    local height = math.max(bottomY + numVar("BottomPadding", 12), 56)
    SKIN:Bang("!SetOption", "Background", "Shape",
        string.format("Rectangle 0,0,%d,%d,10 | Fill Color %s | StrokeWidth 0",
            width, height, SKIN:GetVariable("ColorBg")))
    SKIN:Bang("!UpdateMeter", "Background")
end

function Update()
    if hasBlink then
        flashOn = not flashOn
        applyFlash()
        SKIN:Bang("!Redraw")
    end

    local raw = getRaw()
    if raw == "" then
        return
    end
    if raw == lastRaw then
        return
    end
    lastRaw = raw

    maxRows = numVar("MaxBug", 8)
    local index = 1
    local stamp, errs, wFailed, title = nil, "", "", nil
    changedRows = {}
    baseColors = {}
    rowUrls = {}

    for line in string.gmatch(raw, "([^\n]+)") do
        if string.sub(line, 1, 8) == "@status|" then
            local s, e, fa = string.match(line, "^@status|([^|]*)|([^|]*)|(.*)$")
            if s then
                stamp, errs, wFailed = s, e or "", fa or ""
            end
        elseif string.sub(line, 1, 7) == "@title|" then
            title = string.match(line, "^@title|(.*)$")
        elseif index <= maxRows then
            renderRow(index, line)
            index = index + 1
        end
    end

    local rows = index - 1
    for i = rows + 1, maxRows do
        SKIN:Bang("!SetOption", "MeterBug" .. i, "Y", "0")
        SKIN:Bang("!HideMeter", "MeterBug" .. i)
    end

    renderHeader(title, rows)
    local bottomY = renderStatus(stamp, errs, wFailed, rows)
    drawBackground(bottomY)

    hasBlink = false
    for i = 1, rows do
        if changedRows[i] then
            hasBlink = true
            break
        end
    end
    flashOn = hasBlink
    applyFlash()
    SKIN:Bang("!Redraw")
end

function getColor(line)
    if string.find(line, "%(Assigned%)") then
        return SKIN:GetVariable("ColorAssign")
    elseif string.find(line, "%(Need_?Info%)") then
        return SKIN:GetVariable("ColorNeed")
    elseif string.find(line, "%(Root%-?Caused%)") then
        return SKIN:GetVariable("ColorRoot")
    elseif string.find(line, "%(NEW%)") or string.find(line, "%(New%)")
            or string.find(line, "%(ReOpen%)") or string.find(line, "%(UNCONFIRMED%)") then
        return SKIN:GetVariable("ColorNew")
    else
        return SKIN:GetVariable("ColorDefault")
    end
end
