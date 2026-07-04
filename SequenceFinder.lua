-- Sequence Finder for grandMA3
-- Custom read-only UI: search sequences and show results in a two-column grid.

local pluginName, componentName, signalTable, pluginHandle = select(1, ...)

local PAGE_SIZE = 12
local ROW_HEIGHT = 38
local TEXT_COLOR = "Global.Text"
local HEADER_TEXT_COLOR = "Global.Text"
local state = {
    overlay = nil,
    search = "",
    searchInput = nil,
    searchMode = "both",
    matches = {},
    page = 1,
    tags = {},
    tagPage = 1,
    tagButtons = {},
    tagTitle = nil,
    tagCountLabel = nil,
    modeButtons = {},
    resultTitle = "",
}

local main
local showSearchPanel
local showCompactSearchPanel
local findSequences
local collectTags
local updateTagButtons
local updateModeButtons

local function trim(value)
    return tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function lower(value)
    return string.lower(tostring(value or ""))
end

local function safeSet(object, propertyName, value)
    pcall(function()
        object[propertyName] = value
    end)
end

local function closeOverlay()
    if state.overlay == nil then
        return
    end

    pcall(function()
        state.overlay:ClearUIChildren()
    end)

    state.overlay = nil
end

function SequenceFinderClose()
    closeOverlay()
end

local function captureSearchInput()
    if state.searchInput ~= nil then
        pcall(function()
            state.search = trim(state.searchInput.Content or state.searchInput.Text or state.search)
        end)
    end
end

local function pageCount()
    return math.max(1, math.ceil(#state.matches / PAGE_SIZE))
end

local function tagPageCount()
    return math.max(1, math.ceil(#state.tags / PAGE_SIZE))
end

local function clampPage(page)
    return math.max(1, math.min(page, pageCount()))
end

local function redrawCurrentPage()
    if #state.matches == 0 then
        return
    end

    state.page = clampPage(state.page)
    showGrid(state.search, state.matches, state.page)
end

function SequenceFinderPrevPage()
    state.page = clampPage(state.page - 1)
    redrawCurrentPage()
end

function SequenceFinderNextPage()
    state.page = clampPage(state.page + 1)
    redrawCurrentPage()
end

function SequenceFinderNewSearch()
    showSearchPanel(state.search)
end

function SequenceFinderBrowseTags()
    captureSearchInput()
    showSearchPanel(state.search)
end

function SequenceFinderPrevTagPage()
    state.tagPage = math.max(1, state.tagPage - 1)
    updateTagButtons()
end

function SequenceFinderNextTagPage()
    state.tagPage = math.min(tagPageCount(), state.tagPage + 1)
    updateTagButtons()
end

function SequenceFinderRunSearch()
    local search = state.search

    if state.searchInput ~= nil then
        pcall(function()
            search = state.searchInput.Content or state.searchInput.Text or search
        end)
    end

    search = trim(search)
    local matches = findSequences(search)

    if #matches == 0 then
        MessageBox({
            title = string.format("Sequences matching \"%s\"", search),
            message = "No matching sequences.",
            commands = {
                { value = 1, name = "OK" },
            },
        })
        return
    end

    state.search = search
    state.matches = matches
    state.page = 1
    state.resultTitle = string.format("Sequences matching \"%s\"", search)
    showGrid(search, matches, 1)
end

function SequenceFinderTagClicked(caller)
    local tag = ""

    pcall(function()
        tag = caller.UserData or caller.Text or caller.Content or ""
    end)

    tag = trim(tag)

    if tag == "" then
        return
    end

    state.searchMode = "tags"

    local matches = findSequences(tag)
    if #matches == 0 then
        MessageBox({
            title = string.format("Sequences tagged \"%s\"", tag),
            message = "No matching sequences.",
            commands = {
                { value = 1, name = "OK" },
            },
        })
        return
    end

    state.matches = matches
    state.page = 1
    state.resultTitle = string.format("Sequences tagged \"%s\"", tag)
    showGrid(tag, matches, 1)
end

function SequenceFinderSearchModeName()
    captureSearchInput()
    state.searchMode = "name"
    updateModeButtons()
end

function SequenceFinderSearchModeTags()
    captureSearchInput()
    state.searchMode = "tags"
    updateModeButtons()
end

function SequenceFinderSearchModeBoth()
    captureSearchInput()
    state.searchMode = "both"
    updateModeButtons()
end

if signalTable ~= nil then
    function signalTable.SequenceFinderClose()
        closeOverlay()
    end

    function signalTable.SequenceFinderPrevPage()
        SequenceFinderPrevPage()
    end

    function signalTable.SequenceFinderNextPage()
        SequenceFinderNextPage()
    end

    function signalTable.SequenceFinderNewSearch()
        SequenceFinderNewSearch()
    end

    function signalTable.SequenceFinderBrowseTags()
        SequenceFinderBrowseTags()
    end

    function signalTable.SequenceFinderPrevTagPage()
        SequenceFinderPrevTagPage()
    end

    function signalTable.SequenceFinderNextTagPage()
        SequenceFinderNextTagPage()
    end

    function signalTable.SequenceFinderRunSearch()
        SequenceFinderRunSearch()
    end

    function signalTable.SequenceFinderTagClicked(caller)
        SequenceFinderTagClicked(caller)
    end

    function signalTable.SequenceFinderSearchModeName()
        SequenceFinderSearchModeName()
    end

    function signalTable.SequenceFinderSearchModeTags()
        SequenceFinderSearchModeTags()
    end

    function signalTable.SequenceFinderSearchModeBoth()
        SequenceFinderSearchModeBoth()
    end
end

local function getProperty(object, propertyName)
    if object == nil then
        return nil
    end

    local ok, value = pcall(function()
        return object[propertyName]
    end)

    if ok and value ~= nil and tostring(value) ~= "" then
        return value
    end

    ok, value = pcall(function()
        return object:Get(propertyName)
    end)

    if ok and value ~= nil and tostring(value) ~= "" then
        return value
    end

    return nil
end

local function sequenceName(sequence)
    return tostring(getProperty(sequence, "Name") or getProperty(sequence, "name") or "")
end

local function valueText(value)
    if value == nil then
        return ""
    end

    local valueType = type(value)
    if valueType == "string" or valueType == "number" or valueType == "boolean" then
        return tostring(value)
    end

    if valueType == "table" then
        local parts = {}
        for _, item in pairs(value) do
            local text = valueText(item)
            if text ~= "" then
                parts[#parts + 1] = text
            end
        end
        return table.concat(parts, ", ")
    end

    local name = getProperty(value, "Name")
        or getProperty(value, "name")
        or getProperty(value, "Tag")
        or getProperty(value, "tag")

    if name ~= nil then
        return tostring(name)
    end

    return tostring(value)
end

local function cleanTagText(tags)
    tags = tostring(tags or "")
    tags = tags:gsub(":0", "")
    tags = tags:gsub("%s*,%s*", ", ")
    tags = tags:gsub("^%s+", ""):gsub("%s+$", "")
    return tags
end

local function sequenceTags(sequence)
    local tags = getProperty(sequence, "Tags")
        or getProperty(sequence, "tags")
        or getProperty(sequence, "Tag")
        or getProperty(sequence, "tag")
        or getProperty(sequence, "TagName")
        or getProperty(sequence, "TagNames")
        or getProperty(sequence, "AssignedTags")
        or getProperty(sequence, "AssignedTag")

    return cleanTagText(valueText(tags))
end

local function splitTags(tags)
    local result = {}
    tags = cleanTagText(tags)

    for tag in string.gmatch(tags, "([^,]+)") do
        tag = trim(tag)
        if tag ~= "" then
            result[#result + 1] = tag
        end
    end

    return result
end

local function sequenceNumber(sequence, fallback)
    local number = getProperty(sequence, "No")
        or getProperty(sequence, "No.")
        or getProperty(sequence, "Index")
        or getProperty(sequence, "index")

    return tonumber(number) or fallback
end

local function currentSequencePool()
    local ok, pool = pcall(function()
        return DataPool().Sequences
    end)

    if ok and pool ~= nil then
        return pool
    end

    ok, pool = pcall(function()
        return ShowData().DataPools.Default.Sequences
    end)

    if ok then
        return pool
    end

    return nil
end

local function poolChildren(pool)
    if pool == nil then
        return {}
    end

    local ok, children = pcall(function()
        return pool:Children()
    end)

    if ok and children ~= nil then
        return children
    end

    local result = {}
    local count = 9999

    ok, count = pcall(function()
        return pool:Count()
    end)

    if not ok or count == nil then
        count = 9999
    end

    for index = 1, count do
        local sequence = nil
        ok, sequence = pcall(function()
            return pool[index]
        end)

        if ok and sequence ~= nil then
            result[#result + 1] = sequence
        end
    end

    return result
end

findSequences = function(search)
    local needle = lower(trim(search))
    local matches = {}

    for index, sequence in ipairs(poolChildren(currentSequencePool())) do
        local name = sequenceName(sequence)
        local tags = sequenceTags(sequence)
        local haystack = name

        if state.searchMode == "tags" then
            haystack = tags
        elseif state.searchMode == "both" then
            haystack = name .. " " .. tags
        end

        if name ~= "" and (needle == "" or string.find(lower(haystack), needle, 1, true) ~= nil) then
            matches[#matches + 1] = {
                number = sequenceNumber(sequence, index),
                name = name,
                tags = tags,
            }
        end
    end

    table.sort(matches, function(a, b)
        if a.number == b.number then
            return lower(a.name) < lower(b.name)
        end

        return a.number < b.number
    end)

    return matches
end

collectTags = function()
    local seen = {}
    local tags = {}

    for _, sequence in ipairs(poolChildren(currentSequencePool())) do
        for _, tag in ipairs(splitTags(sequenceTags(sequence))) do
            local key = lower(tag)
            if seen[key] == nil then
                seen[key] = true
                tags[#tags + 1] = tag
            end
        end
    end

    table.sort(tags, function(a, b)
        return lower(a) < lower(b)
    end)

    return tags
end

local function makeCell(parent, column, row, text, enabled)
    local cell = parent:Append("Button")
    cell.Text = text
    cell.Content = text
    cell.Anchors = tostring(column) .. "," .. tostring(row)
    cell.Enabled = "Yes"

    safeSet(cell, "TextalignmentH", "Left")
    safeSet(cell, "TextAlignmentH", "Left")
    safeSet(cell, "TextAlignH", "Left")
    safeSet(cell, "AlignmentH", "Left")
    safeSet(cell, "Padding", "8,0,8,0")
    safeSet(cell, "TextColor", TEXT_COLOR)
    safeSet(cell, "ForeColor", TEXT_COLOR)
    safeSet(cell, "FontColor", TEXT_COLOR)
    safeSet(cell, "Color", TEXT_COLOR)

    return cell
end

local function addRowSizing(grid, rows)
    for row = 0, rows - 1 do
        safeSet(grid, "Row" .. tostring(row), ROW_HEIGHT)
        safeSet(grid, "Rows." .. tostring(row), ROW_HEIGHT)
    end
end

local function styleButton(button)
    safeSet(button, "TextColor", HEADER_TEXT_COLOR)
    safeSet(button, "ForeColor", HEADER_TEXT_COLOR)
    safeSet(button, "FontColor", HEADER_TEXT_COLOR)
    safeSet(button, "Color", HEADER_TEXT_COLOR)
end

local function styleModeButton(button, mode)
    styleButton(button)

    if state.searchMode == mode then
        safeSet(button, "BackColor", "Global.Focus")
        safeSet(button, "Texture", "corner2")
    else
        safeSet(button, "BackColor", "")
        safeSet(button, "Texture", "")
    end
end

local function makeTagButton(parent, column, row, tag)
    local button = parent:Append("Button")
    button.Text = tag
    button.Content = tag
    button.UserData = tag
    button.Anchors = tostring(column) .. "," .. tostring(row)
    button.PluginComponent = pluginHandle
    button.Clicked = "SequenceFinderTagClicked"
    safeSet(button, "TextalignmentH", "Left")
    safeSet(button, "TextAlignmentH", "Left")
    safeSet(button, "Padding", "8,0,8,0")
    safeSet(button, "TextColor", TEXT_COLOR)
    safeSet(button, "ForeColor", TEXT_COLOR)
    safeSet(button, "FontColor", TEXT_COLOR)
    return button
end

updateModeButtons = function()
    if state.modeButtons.name ~= nil then
        styleModeButton(state.modeButtons.name, "name")
    end

    if state.modeButtons.tags ~= nil then
        styleModeButton(state.modeButtons.tags, "tags")
    end

    if state.modeButtons.both ~= nil then
        styleModeButton(state.modeButtons.both, "both")
    end
end

updateTagButtons = function()
    if state.tagTitle ~= nil then
        local title = string.format("Available Tags - Page %d of %d", state.tagPage, tagPageCount())
        safeSet(state.tagTitle, "Text", title)
        safeSet(state.tagTitle, "Content", title)
    end

    local tagStart = ((state.tagPage - 1) * PAGE_SIZE) + 1

    for index, button in ipairs(state.tagButtons) do
        local tag = state.tags[tagStart + index - 1] or ""
        safeSet(button, "Text", tag)
        safeSet(button, "Content", tag)
        safeSet(button, "UserData", tag)
    end

    if state.tagCountLabel ~= nil then
        local countText = string.format("%d tag(s)", #state.tags)
        safeSet(state.tagCountLabel, "Text", countText)
        safeSet(state.tagCountLabel, "Content", countText)
    end
end

local function makeBaseCell(parent, column, row, text, enabled)
    local cell = parent:Append("Button")
    cell.Text = text
    cell.Content = text
    cell.Anchors = tostring(column) .. "," .. tostring(row)
    cell.Enabled = "Yes"

    safeSet(cell, "TextalignmentH", "Left")
    safeSet(cell, "TextAlignmentH", "Left")
    safeSet(cell, "TextAlignH", "Left")
    safeSet(cell, "AlignmentH", "Left")
    safeSet(cell, "Padding", "8,0,8,0")
    safeSet(cell, "TextColor", TEXT_COLOR)
    safeSet(cell, "ForeColor", TEXT_COLOR)
    safeSet(cell, "FontColor", TEXT_COLOR)
    safeSet(cell, "Color", TEXT_COLOR)

    return cell
end

local function showFallbackDialog(search, matches)
    local lines = {
        "Custom grid could not be opened.",
        "",
        "Seq #    Name    Tags",
        "------------------------------",
    }

    for index = 1, math.min(#matches, PAGE_SIZE) do
        local match = matches[index]
        lines[#lines + 1] = tostring(match.number) .. "    " .. match.name .. "    " .. tostring(match.tags or "")
    end

    MessageBox({
        title = "Sequence Finder",
        message = table.concat(lines, "\n"),
        commands = {
            { value = 1, name = "OK" },
        },
    })
end

showCompactSearchPanel = function(previousSearch)
    local ok = pcall(function()
        local display = GetFocusDisplay()
        local overlay = display.ScreenOverlay
        overlay:ClearUIChildren()
        state.overlay = overlay

        local base = overlay:Append("BaseInput")
        base.Name = "SequenceFinderSearch"
        base.W = 720
        base.H = 240
        base.Columns = 3
        base.Rows = 5
        base.AutoClose = "Yes"
        safeSet(base, "Column0", 240)
        safeSet(base, "Column1", 240)
        safeSet(base, "Column2", 240)
        addRowSizing(base, 5)

        local titleText = "Sequence Finder"
        local title = base:Append("TitleBar")
        title.Text = titleText
        title.Content = titleText
        title.Title = titleText
        title.Name = titleText
        title.Anchors = "0,0,2,0"

        local label = base:Append("Button")
        label.Text = "Search sequence name or tag"
        label.Content = label.Text
        label.Enabled = "Yes"
        label.Anchors = "0,1,2,1"
        safeSet(label, "TextalignmentH", "Left")
        safeSet(label, "TextAlignmentH", "Left")
        safeSet(label, "Padding", "8,0,8,0")
        safeSet(label, "TextColor", TEXT_COLOR)
        safeSet(label, "ForeColor", TEXT_COLOR)
        safeSet(label, "FontColor", TEXT_COLOR)

        local input = base:Append("LineEdit")
        input.Text = tostring(previousSearch or "")
        input.Content = tostring(previousSearch or "")
        input.Anchors = "0,2,2,2"
        state.searchInput = input

        local searchButton = base:Append("Button")
        searchButton.Text = "Search"
        searchButton.Anchors = "1,3"
        searchButton.PluginComponent = pluginHandle
        searchButton.Clicked = "SequenceFinderRunSearch"
        styleButton(searchButton)

        local browseTags = base:Append("Button")
        browseTags.Text = "Browse Tags"
        browseTags.Anchors = "0,4"
        browseTags.PluginComponent = pluginHandle
        browseTags.Clicked = "SequenceFinderBrowseTags"
        styleButton(browseTags)

        local close = base:Append("Button")
        close.Text = "Close"
        close.Anchors = "2,4"
        close.PluginComponent = pluginHandle
        close.Clicked = "SequenceFinderClose"
        styleButton(close)
    end)

    if not ok then
        MessageBox({
            title = "Sequence Finder",
            message = "Could not open the search panel.",
            commands = {
                { value = 1, name = "OK" },
            },
        })
    end
end

showSearchPanel = function(previousSearch)
    local okTags, tags = pcall(function()
        return collectTags()
    end)

    if okTags and tags ~= nil then
        state.tags = tags
    else
        state.tags = {}
    end

    state.tagPage = math.max(1, math.min(state.tagPage, tagPageCount()))

    local ok = pcall(function()
        local display = GetFocusDisplay()
        local overlay = display.ScreenOverlay
        overlay:ClearUIChildren()
        state.overlay = overlay
        state.tagButtons = {}
        state.tagTitle = nil
        state.tagCountLabel = nil
        state.modeButtons = {}

        local base = overlay:Append("BaseInput")
        base.Name = "SequenceFinderSearch"
        base.W = 720
        base.H = 610
        base.Columns = 3
        base.Rows = 15
        base.AutoClose = "Yes"
        safeSet(base, "Column0", 240)
        safeSet(base, "Column1", 240)
        safeSet(base, "Column2", 240)
        addRowSizing(base, 15)

        local titleText = "Sequence Finder"
        local title = base:Append("TitleBar")
        title.Text = titleText
        title.Content = titleText
        title.Title = titleText
        title.Name = titleText
        title.Anchors = "0,0,2,0"

        local label = base:Append("Button")
        label.Text = "Search sequence name"
        label.Content = label.Text
        label.Enabled = "Yes"
        label.Anchors = "0,1,2,1"
        safeSet(label, "TextalignmentH", "Left")
        safeSet(label, "TextAlignmentH", "Left")
        safeSet(label, "Padding", "8,0,8,0")
        safeSet(label, "TextColor", TEXT_COLOR)
        safeSet(label, "ForeColor", TEXT_COLOR)
        safeSet(label, "FontColor", TEXT_COLOR)

        local input = base:Append("LineEdit")
        input.Text = tostring(previousSearch or "")
        input.Content = tostring(previousSearch or "")
        input.Anchors = "0,2,2,2"
        state.searchInput = input

        local modeName = base:Append("Button")
        modeName.Text = "Name"
        modeName.Anchors = "0,3"
        modeName.PluginComponent = pluginHandle
        modeName.Clicked = "SequenceFinderSearchModeName"
        state.modeButtons.name = modeName
        styleModeButton(modeName, "name")

        local modeTags = base:Append("Button")
        modeTags.Text = "Tags"
        modeTags.Anchors = "1,3"
        modeTags.PluginComponent = pluginHandle
        modeTags.Clicked = "SequenceFinderSearchModeTags"
        state.modeButtons.tags = modeTags
        styleModeButton(modeTags, "tags")

        local modeBoth = base:Append("Button")
        modeBoth.Text = "Both"
        modeBoth.Anchors = "2,3"
        modeBoth.PluginComponent = pluginHandle
        modeBoth.Clicked = "SequenceFinderSearchModeBoth"
        state.modeButtons.both = modeBoth
        styleModeButton(modeBoth, "both")

        local searchButton = base:Append("Button")
        searchButton.Text = "Search"
        searchButton.Anchors = "1,4"
        searchButton.PluginComponent = pluginHandle
        searchButton.Clicked = "SequenceFinderRunSearch"
        styleButton(searchButton)

        local close = base:Append("Button")
        close.Text = "Close"
        close.Anchors = "2,4"
        close.PluginComponent = pluginHandle
        close.Clicked = "SequenceFinderClose"
        styleButton(close)

        local tagTitle = base:Append("Button")
        tagTitle.Text = string.format("Available Tags - Page %d of %d", state.tagPage, tagPageCount())
        tagTitle.Content = tagTitle.Text
        tagTitle.Enabled = "Yes"
        tagTitle.Anchors = "0,5,2,5"
        state.tagTitle = tagTitle
        safeSet(tagTitle, "TextalignmentH", "Left")
        safeSet(tagTitle, "TextAlignmentH", "Left")
        safeSet(tagTitle, "Padding", "8,0,8,0")
        safeSet(tagTitle, "BackColor", "Global.Focus")
        safeSet(tagTitle, "Texture", "corner2")
        safeSet(tagTitle, "TextColor", HEADER_TEXT_COLOR)
        safeSet(tagTitle, "ForeColor", HEADER_TEXT_COLOR)
        safeSet(tagTitle, "FontColor", HEADER_TEXT_COLOR)

        if #state.tags == 0 then
            makeBaseCell(base, 0, 6, "No tags found on sequences.", false)
            makeBaseCell(base, 1, 6, "", false)
            makeBaseCell(base, 2, 6, "", false)

            for row = 7, 9 do
                for column = 0, 2 do
                    makeBaseCell(base, column, row, "", false)
                end
            end
        else
            local tagStart = ((state.tagPage - 1) * PAGE_SIZE) + 1
            local tagEnd = math.min(#state.tags, tagStart + PAGE_SIZE - 1)
            local tagIndex = tagStart

            for row = 6, 9 do
                for column = 0, 2 do
                    if tagIndex <= tagEnd then
                        state.tagButtons[#state.tagButtons + 1] = makeTagButton(base, column, row, state.tags[tagIndex])
                    else
                        state.tagButtons[#state.tagButtons + 1] = makeTagButton(base, column, row, "")
                    end

                    tagIndex = tagIndex + 1
                end
            end
        end

        local tagPrev = base:Append("Button")
        tagPrev.Text = "Tag Previous"
        tagPrev.Anchors = "0,10"
        tagPrev.PluginComponent = pluginHandle
        tagPrev.Clicked = "SequenceFinderPrevTagPage"
        styleButton(tagPrev)

        local tagNext = base:Append("Button")
        tagNext.Text = "Tag Next"
        tagNext.Anchors = "1,10"
        tagNext.PluginComponent = pluginHandle
        tagNext.Clicked = "SequenceFinderNextTagPage"
        styleButton(tagNext)

        state.tagCountLabel = makeBaseCell(base, 2, 10, string.format("%d tag(s)", #state.tags), false)
    end)

    if not ok then
        local fallbackOk = pcall(function()
            local search = TextInput("Sequence name contains", tostring(previousSearch or ""))
            if search == nil then
                return
            end

            search = trim(search)
            local matches = findSequences(search)

            if #matches == 0 then
                MessageBox({
                    title = string.format("Sequences matching \"%s\"", search),
                    message = "No matching sequences.",
                    commands = {
                        { value = 1, name = "OK" },
                    },
                })
                return
            end

            state.search = search
            state.matches = matches
            state.page = 1
            showGrid(search, matches, 1)
        end)

        if not fallbackOk then
            MessageBox({
                title = "Sequence Finder",
                message = "Could not open the search panel.",
                commands = {
                    { value = 1, name = "OK" },
                },
            })
        end
    end
end

function showGrid(search, matches, page)
    local ok = pcall(function()
        local display = GetFocusDisplay()
        local overlay = display.ScreenOverlay
        overlay:ClearUIChildren()
        state.overlay = overlay
        state.matches = matches
        state.page = clampPage(page or state.page or 1)

        local pages = pageCount()
        local startIndex = ((state.page - 1) * PAGE_SIZE) + 1
        local endIndex = math.min(#matches, startIndex + PAGE_SIZE - 1)
        local visibleRows = math.max(0, endIndex - startIndex + 1)
        local totalRows = PAGE_SIZE + 6
        local height = math.min(900, 30 + (totalRows * ROW_HEIGHT))

        local base = overlay:Append("BaseInput")
        base.Name = "SequenceFinderGrid"
        base.W = 980
        base.H = height
        base.Columns = 3
        base.Rows = totalRows
        base.AutoClose = "Yes"
        safeSet(base, "Column0", 110)
        safeSet(base, "Column1", 380)
        safeSet(base, "Column2", 490)
        addRowSizing(base, totalRows)

        local titleText = state.resultTitle
        if titleText == nil or titleText == "" then
            titleText = string.format("Sequences matching \"%s\"", search)
        end
        local title = base:Append("TitleBar")
        title.Text = titleText
        title.Content = titleText
        title.Title = titleText
        title.Name = titleText
        title.Anchors = "0,0,2,0"

        local titleLabel = base:Append("Button")
        titleLabel.Text = titleText
        titleLabel.Content = titleText
        titleLabel.Enabled = "No"
        titleLabel.Anchors = "0,0,2,0"
        safeSet(titleLabel, "TextalignmentH", "Left")
        safeSet(titleLabel, "TextAlignmentH", "Left")
        safeSet(titleLabel, "TextAlignH", "Left")
        safeSet(titleLabel, "AlignmentH", "Left")
        safeSet(titleLabel, "Padding", "8,0,8,0")
        safeSet(titleLabel, "BackColor", "Global.Focus")
        safeSet(titleLabel, "Texture", "corner2")
        safeSet(titleLabel, "TextColor", HEADER_TEXT_COLOR)
        safeSet(titleLabel, "ForeColor", HEADER_TEXT_COLOR)
        safeSet(titleLabel, "FontColor", HEADER_TEXT_COLOR)
        safeSet(titleLabel, "Color", HEADER_TEXT_COLOR)

        makeBaseCell(base, 0, 1, string.format("%d match(es)", #matches), false)
        makeBaseCell(base, 1, 1, string.format("Page %d of %d", state.page, pages), false)
        makeBaseCell(base, 2, 1, "Mode: " .. state.searchMode, false)
        local seqHeader = makeBaseCell(base, 0, 2, "Seq #", false)
        local nameHeader = makeBaseCell(base, 1, 2, "Name", false)
        local tagsHeader = makeBaseCell(base, 2, 2, "Tags", false)
        safeSet(seqHeader, "BackColor", "Global.Focus")
        safeSet(nameHeader, "BackColor", "Global.Focus")
        safeSet(tagsHeader, "BackColor", "Global.Focus")
        safeSet(seqHeader, "Texture", "corner0")
        safeSet(nameHeader, "Texture", "corner0")
        safeSet(tagsHeader, "Texture", "corner0")
        safeSet(seqHeader, "TextColor", HEADER_TEXT_COLOR)
        safeSet(nameHeader, "TextColor", HEADER_TEXT_COLOR)
        safeSet(tagsHeader, "TextColor", HEADER_TEXT_COLOR)
        safeSet(seqHeader, "ForeColor", HEADER_TEXT_COLOR)
        safeSet(nameHeader, "ForeColor", HEADER_TEXT_COLOR)
        safeSet(tagsHeader, "ForeColor", HEADER_TEXT_COLOR)
        safeSet(seqHeader, "FontColor", HEADER_TEXT_COLOR)
        safeSet(nameHeader, "FontColor", HEADER_TEXT_COLOR)
        safeSet(tagsHeader, "FontColor", HEADER_TEXT_COLOR)

        for index = startIndex, endIndex do
            local match = matches[index]
            local row = (index - startIndex) + 3
            makeBaseCell(base, 0, row, tostring(match.number), false)
            makeBaseCell(base, 1, row, match.name, false)
            makeBaseCell(base, 2, row, tostring(match.tags or ""), false)
        end

        local navRow = totalRows - 2
        local prev = base:Append("Button")
        prev.Text = "Previous"
        prev.Anchors = "0," .. tostring(navRow)
        prev.PluginComponent = pluginHandle
        prev.Clicked = "SequenceFinderPrevPage"
        styleButton(prev)

        local nextButton = base:Append("Button")
        nextButton.Text = "Next"
        nextButton.Anchors = "1," .. tostring(navRow)
        nextButton.PluginComponent = pluginHandle
        nextButton.Clicked = "SequenceFinderNextPage"
        styleButton(nextButton)

        local newSearch = base:Append("Button")
        newSearch.Text = "New Search"
        newSearch.Anchors = "2," .. tostring(navRow)
        newSearch.PluginComponent = pluginHandle
        newSearch.Clicked = "SequenceFinderNewSearch"
        styleButton(newSearch)

        local close = base:Append("Button")
        close.Text = "Close"
        close.Anchors = "0," .. tostring(totalRows - 1) .. ",2," .. tostring(totalRows - 1)
        close.PluginComponent = pluginHandle
        close.Clicked = "SequenceFinderClose"
        styleButton(close)
    end)

    if not ok then
        showFallbackDialog(search, matches)
    end
end

main = function()
    showSearchPanel(state.search)
end

return main
