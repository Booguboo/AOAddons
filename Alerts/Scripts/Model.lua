local A = AlertsAddon

local currentSettings = nil

local function CollectCombineNames(rule)
    local names = {}
    for i = 1, 3 do
        local text = A.Trim(A.Text(rule["conditionBuff" .. i]))
        if text ~= "" then
            names[#names + 1] = text
        end
    end
    return names
end

local function NormalizeRule(rule)
    if rule.textEnabled == nil then
        rule.textEnabled = not rule.soundOnly
        if rule.soundOnly then rule.sound = true end
    end
    if rule.minStacksEnabled == nil then
        rule.minStacksEnabled = rule.trigger ~= "time" and (tonumber(rule.stacks) or 1) > 1
    end
    if rule.remainingEnabled == nil then
        rule.remainingEnabled = rule.trigger == "time"
    end
    if type(rule.combineNames) ~= "table" then
        rule.combineNames = CollectCombineNames(rule)
    end
    if rule.kind == "casting" then
        if rule.castingAllies == nil then
            rule.castingAllies = rule.onAllies == true and rule.playersOnly ~= true
        end
        if rule.castingEnemies == nil then
            rule.castingEnemies = rule.onEnemies == true and rule.playersOnly ~= true
        end
    end
    for key, defaultValue in pairs(A.Defaults) do
        if rule[key] == nil then
            rule[key] = A.Copy(defaultValue)
        end
        if type(defaultValue) == "boolean" then
            rule[key] = rule[key] == true
        end
    end
    rule.name = A.Text(rule.name)
    rule.matchName = A.Text(rule.matchName)
    if rule.kind ~= "spell" and rule.kind ~= "casting" then
        rule.kind = "buff"
    end
    rule.trigger = rule.remainingEnabled and not rule.minStacksEnabled and "time" or "stacks"
    for key, range in pairs(A.Numbers) do
        local number = tonumber(rule[key])
        if not number or number ~= number or number == math.huge or number == -math.huge then
            number = A.Defaults[key]
        end
        rule[key] = math.max(range[1], math.min(range[2], math.floor(number)))
    end
    for key, defaultValue in pairs(A.Defaults) do
        if type(defaultValue) == "string" then
            rule[key] = A.Text(rule[key])
        end
    end
    if type(rule.unlessNames) ~= "table" then
        rule.unlessNames = {}
    end
    rule.soundOnly = not rule.textEnabled
    rule.effect = math.max(0, math.min(11, math.floor(tonumber(rule.effect) or 0)))
    rule.textAlign = math.max(1, math.min(3, math.floor(tonumber(rule.textAlign) or 2)))
    rule.iconSide = rule.iconSide == 2 and 2 or 1
    rule.panelId = tonumber(rule.panelId) or 1
    local validFont = false
    for _, font in ipairs(A.Fonts) do
        if font == rule.fontType then
            validFont = true
            break
        end
    end
    if not validFont then rule.fontType = "Targeter" end
    local validSound = false
    for _, sound in ipairs(A.SoundNames) do
        if sound == rule.soundName then
            validSound = true
            break
        end
    end
    if not validSound then rule.soundName = A.Defaults.soundName end
end

function A.Settings()
    return currentSettings
end

function A.List()
    return currentSettings and currentSettings.rules or {}
end

function A.Contains(rule)
    if not currentSettings then return nil end
    for index, item in ipairs(currentSettings.rules) do
        if item == rule then return index end
    end
    return nil
end

function A.Changed(force, rule)
    A.Save()
    if A.Configure then
        A.Configure(force ~= false, rule)
    end
end

function A.Add(name)
    if not currentSettings then return nil end
    if A.Trim(name) == "" or not currentSettings.enabled then return nil end
    local rule = A.Copy(A.Defaults)
    rule.name = name
    rule.id = currentSettings.nextId
    currentSettings.nextId = currentSettings.nextId + 1
    table.insert(currentSettings.rules, rule)
    A.Changed(true, rule)
    return rule
end

function A.Update(rule, field, value)
    if not currentSettings or not currentSettings.enabled or not A.Contains(rule) then
        return false
    end
    if field ~= "name" and A.Defaults[field] == nil then
        return false
    end
    rule[field] = value
    if field == "soundOnly" then
        rule.textEnabled = not value
        if value then rule.sound = true end
    elseif field == "textEnabled" then
        rule.soundOnly = not value
    elseif field == "trigger" then
        rule.minStacksEnabled = value ~= "time"
        rule.remainingEnabled = value == "time"
    elseif field == "stacks" then
        rule.minStacksEnabled = true
    elseif field == "seconds" then
        rule.remainingEnabled = true
    elseif field:match("^conditionBuff[123]$") then
        rule.combineNames = CollectCombineNames(rule)
    end
    NormalizeRule(rule)
    if field == "textEnabled" or field == "sound" or field == "soundOnly" or field == "panelId" then
        A.Changed(true, false)
        return true
    end
    local visualOnly =
        field:match("^show") or field:match("^self") or field:match("^ally") or field:match("^enemy") or
        (A.Numbers[field] and (
            field == "duration" or field == "opacity" or
            (not field:match("Size$") and not field:match("^outline") and not field:match("^shadow") and
                (field == "r" or field == "g" or field == "b"))
        )) or
        field == "name" or field == "soundVolume" or field == "soundName" or field == "fontType" or
        field == "effect" or field == "textAlign" or field == "iconSide" or field == "shadow" or
        field == "iconGap"
    A.Changed(not visualOnly, rule)
    return true
end

function A.Delete(rule)
    if not currentSettings then return false end
    local index = A.Contains(rule)
    if not currentSettings.enabled or not index then return false end
    table.remove(currentSettings.rules, index)
    A.Changed(true, rule)
    return true
end

function A.Duplicate(rule)
    if not currentSettings or not currentSettings.enabled or not A.Contains(rule) then return nil end
    local copy = A.Copy(rule)
    copy.id = currentSettings.nextId
    currentSettings.nextId = currentSettings.nextId + 1
    copy.name = copy.name .. " (2)"
    table.insert(currentSettings.rules, copy)
    A.Changed(true, copy)
    return copy
end

local function ListMove(list, fromIndex, toIndex)
    if type(fromIndex) ~= "number" or type(toIndex) ~= "number" then return false end
    fromIndex = math.floor(fromIndex)
    toIndex = math.floor(toIndex)
    if fromIndex == toIndex then return false end
    if fromIndex < 1 or fromIndex > #list or toIndex < 1 or toIndex > #list then return false end
    local item = table.remove(list, fromIndex)
    if not item then return false end
    table.insert(list, toIndex, item)
    return true
end

function A.Move(fromIndex, toIndex)
    if not currentSettings or not currentSettings.enabled then return false end
    if not ListMove(currentSettings.rules, fromIndex, toIndex) then return false end
    A.Changed(false)
    return true
end

function A.AddPanel(name)
    if not currentSettings then return nil end
    local trimmed = A.Trim(name)
    if not currentSettings.enabled or trimmed == "" then return nil end
    local panel = {
        enabled = true,
        id = currentSettings.nextId,
        locked = true,
        maxLines = 4,
        name = trimmed,
        upward = false,
        width = 640,
    }
    currentSettings.nextId = currentSettings.nextId + 1
    table.insert(currentSettings.panels, panel)
    A.Changed(false)
    return panel
end

function A.ContainsPanel(panel)
    if not currentSettings then return nil end
    for index, item in ipairs(currentSettings.panels) do
        if item == panel then return index end
    end
    return nil
end

function A.UpdatePanel(panel, field, value)
    if not currentSettings or not currentSettings.enabled or not A.ContainsPanel(panel) then
        return false
    end
    if field == "name" then
        if A.Trim(A.Text(value)) == "" then return false end
        value = A.Text(value)
    elseif field == "enabled" or field == "upward" then
        value = value == true
    elseif field == "width" or field == "maxLines" then
        if not tonumber(value) or value ~= value or value == math.huge or value == -math.huge then
            return false
        end
        if field == "width" then
            value = math.max(180, math.min(1200, math.floor(value)))
        else
            value = math.max(1, math.min(12, math.floor(value)))
        end
    else
        return false
    end
    if panel[field] == value then return true end
    panel[field] = value
    A.Changed(field == "enabled", false)
    return true
end

function A.MovePanel(fromIndex, toIndex)
    if not currentSettings or not currentSettings.enabled then return false end
    if not ListMove(currentSettings.panels, fromIndex, toIndex) then return false end
    A.Changed(false)
    return true
end

function A.DeletePanel(panel)
    if not currentSettings or not currentSettings.enabled or not panel or panel.id == 1 then
        return false
    end
    for index, item in ipairs(currentSettings.panels) do
        if item == panel then
            table.remove(currentSettings.panels, index)
            for _, rule in ipairs(currentSettings.rules) do
                if rule.panelId == panel.id then
                    rule.panelId = 1
                end
            end
            A.Changed(true, false)
            return true
        end
    end
    return false
end

local function RepairSettingsStrings(value)
    if type(value) ~= "table" then return end
    for key, item in pairs(value) do
        if type(item) == "string" then
            value[key] = A.RepairText(item)
        elseif type(item) == "table" then
            RepairSettingsStrings(item)
        end
    end
end

function A.Normalize(settings)
    currentSettings = settings
    RepairSettingsStrings(settings)
    if type(settings.rules) ~= "table" then settings.rules = {} end
    if type(settings.panels) ~= "table" then settings.panels = {} end
    local nextId = math.floor(tonumber(settings.nextId) or 2)
    settings.nextId = math.max(2, nextId)
    local used = {}
    for index = #settings.rules, 1, -1 do
        if type(settings.rules[index]) ~= "table" then
            table.remove(settings.rules, index)
        end
    end
    for _, rule in ipairs(settings.rules) do
        local id = tonumber(rule.id)
        if not id or id < 2 or id % 1 ~= 0 or used[id] then
            id = settings.nextId
            settings.nextId = settings.nextId + 1
        end
        rule.id = id
        used[id] = true
        settings.nextId = math.max(settings.nextId, id + 1)
        NormalizeRule(rule)
    end
    local hasDefault = false
    for index = #settings.panels, 1, -1 do
        local panel = settings.panels[index]
        if type(panel) ~= "table" then
            table.remove(settings.panels, index)
        else
            panel.id = tonumber(panel.id) or settings.nextId
            if used[panel.id] then
                panel.id = settings.nextId
            end
            settings.nextId = math.max(settings.nextId, panel.id + 1)
            used[panel.id] = true
            panel.name = A.Text(panel.name)
            panel.width = math.max(180, math.min(1200, tonumber(panel.width) or 640))
            panel.maxLines = math.max(1, math.min(12, math.floor(tonumber(panel.maxLines) or 4)))
            panel.locked = true
            panel.enabled = panel.enabled ~= false
            panel.upward = panel.upward == true
            if panel.id == 1 then hasDefault = true end
        end
    end
    if not hasDefault then
        table.insert(settings.panels, 1, {
            enabled = true,
            id = 1,
            locked = true,
            maxLines = 4,
            name = A.T("defaultPanel"),
            upward = false,
            width = 640,
        })
    end
    local panelIds = {}
    for _, panel in ipairs(settings.panels) do
        panelIds[panel.id] = true
    end
    for _, rule in ipairs(settings.rules) do
        if not panelIds[rule.panelId] then
            rule.panelId = 1
        end
    end
end
