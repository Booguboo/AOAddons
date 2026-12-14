local A = AlertsAddon
local UI = A.UI
local ValidWidget = A.IsValidWidget
local SafeCall = A.SafeCall

local Display = {}
A.Display = Display

local panels = {}
local positioning = false
local previewState = nil
local previewScope = "alertLivePreview"
local soundSet = {}
local soundGroup = nil
local soundInstances = {}
local timerHandler = nil
local SyncTimer

for _, soundName in ipairs(A.SoundNames) do
    soundSet[soundName] = true
end

local function NowMs()
    return mission.GetPlayTimeMs()
end

local function ColorHex(r, g, b)
    return string.format("0xff%02x%02x%02x", r or 0, g or 0, b or 0)
end

local function UpdatePlacement(widget, placement)
    if not ValidWidget(widget) then return end
    local current = widget:GetPlacementPlain()
    local changed = false
    for key, value in pairs(placement) do
        if current[key] ~= value then
            changed = true
            break
        end
    end
    if changed then widget:SetPlacementPlain(placement) end
end

local function ShowWidget(widget, show)
    if not ValidWidget(widget) then return end
    if widget:IsVisible() ~= show then widget:Show(show) end
end

local function StopSlotEffects(slot)
    if not ValidWidget(slot.root) then return end
    if slot.fadeAnimated then
        pcall(function() slot.root:FinishFadeEffect(false, false) end)
        slot.fadeAnimated = nil
    end
    if slot.textScaled then
        SafeCall(function()
            slot.text:FinishTextScaleEffect(false, false)
            slot.text:SetTextScale(1)
        end)
        slot.textScaled = nil
    end
    if slot.iconMotion == "move" then
        SafeCall(function() slot.icon:FinishMoveEffect(false, false) end)
    elseif slot.iconMotion == "rotate" then
        SafeCall(function() slot.icon:FinishRotationEffect(false, false) end)
    end
    slot.iconMotion = nil
end

local function ResetSlot(slot)
    StopSlotEffects(slot)
    if ValidWidget(slot.root) then slot.root:Show(false) end
    slot.countdownEnds = nil
    slot.key = nil
    slot.persistent = nil
    slot.ends = nil
    slot.data = nil
    slot.opacity = nil
end

local function DestroyPanel(panel)
    UI.OnScopeClear(panel.scope, "AlertsDrag", nil)
    if panel.handle then
        pcall(DnD.Remove, panel.handle)
    end
    for _, slot in ipairs(panel.slots) do
        ResetSlot(slot)
        UI.ClearScope(slot.scope)
    end
    panel.slots = {}
    UI.ClearScope(panel.scope)
end

local function EnsurePanel(cfg)
    local panel = panels[cfg.id]
    if not panel then
        local scope = "alertPanel:" .. tostring(cfg.id)
        panel = {
            scope = scope,
            slots = {},
            cfg = cfg,
        }
        panels[cfg.id] = panel
        panel.root = UI.New("Panel", mainForm, "AlertsAlertPanel_" .. cfg.id, 0, 0, cfg.width, 150, scope)
        if panel.root then
            panel.root:SetPlacementPlain({
                alignX = WIDGET_ALIGN_CENTER,
                alignY = WIDGET_ALIGN_LOW,
                posX = 0,
                posY = 240,
                sizeX = cfg.width,
                sizeY = 150,
            })
            panel.root:SetPriority(95)
            panel.root:SetTransparentInput(false)
            panel.root:SetPickChildrenOnly(true)
            panel.root:SetClipContent(false)
            panel.handle = UI.Button(panel.root, "", 0, 0, cfg.width, function() end, scope, "BlackGoldButton")
            if panel.handle then
                panel.handle:SetPlacementPlain({ sizeY = 44 })
                panel.handle:SetName("AlertsAlertMove_" .. cfg.id)
            end
            DnD.Init(panel.root, panel.handle, "Alerts.AlertPanel." .. cfg.id, true)
            UI.OnScopeClear(scope, "AlertsDrag", function()
                if panel.handle then
                    pcall(DnD.Remove, panel.handle)
                end
            end)
        end
    end

    panel.cfg = cfg
    if panel.root then
        UpdatePlacement(panel.root, {
            sizeX = cfg.width,
            sizeY = positioning and 44 or cfg.maxLines * 80 + 30,
        })
        if panel.handle then
            UpdatePlacement(panel.handle, { sizeX = cfg.width })
            if panel.name ~= cfg.name then
                UI.Text(panel.handle, cfg.name)
                panel.name = cfg.name
            end
        end
        if panel.editing ~= positioning then
            panel.root:SetPriority(positioning and 200 or 95)
            ShowWidget(panel.handle, positioning)
            if panel.handle then pcall(DnD.Enable, panel.handle, positioning) end
            panel.root:SetTransparentInput(not positioning)
            panel.editing = positioning
        end
    end

    for index = #panel.slots, cfg.maxLines + 1, -1 do
        local slot = panel.slots[index]
        if slot then
            ResetSlot(slot)
            UI.ClearScope(slot.scope)
            table.remove(panel.slots, index)
        end
    end
    return panel
end

local function BuildMessage(data)
    local rule = data.rule
    local template = rule[data.role .. (data.expire and "Expire" or "Appear")] or ""
    if template == "" then
        local key =
            (rule.kind == "casting" and "castingMessage") or
            (rule.kind == "spell" and "spellMessage") or
            (data.expire and "expireMessage") or
            "buffMessage"
        template = A.T(key)
    end
    local hasUnit = template:find("{unit}", 1, true)
    local hasCounter = template:find(rule.trigger == "time" and "{seconds}" or "{stacks}", 1, true)
    local tokens = {
        unit = data.unit or "",
        buff = data.matchName or rule.matchName,
        spell = data.matchName or rule.matchName,
        stacks = tostring(data.stacks or 0),
        seconds = tostring(math.ceil(data.seconds or 0)),
    }
    template = template:gsub("{(%a+)}", function(key)
        return tokens[key] or ("{" .. key .. "}")
    end)
    if rule.showPlayerName and not hasUnit and data.unit ~= "" then
        template = data.unit .. ": " .. template
    end
    if rule.showCounter and not hasCounter and rule.kind == "buff" then
        template = template .. " (" .. (rule.trigger == "time" and (tokens.seconds .. "s") or tokens.stacks) .. ")"
    end
    return template
end

local function UpdateSlotCaption(slot, data)
    local message = BuildMessage(data)
    if slot.caption ~= message then
        UI.Text(slot.text, message)
        slot.caption = message
    end
end

local function ResolveTexture(data, cache)
    if not data.texture and data.spellId then
        local cached = cache and cache.spells[data.spellId]
        if cached == nil then
            cached = SafeCall(spellLib.GetIcon, data.spellId) or false
            if cache then cache.spells[data.spellId] = cached end
        end
        data.texture = cached or nil
    end
    if data.texture then return data.texture end
    local name = data.rule.matchName
    local cached = cache and cache.catalog[name]
    if cached == nil then
        cached = A.Icons.Get(name) or false
        if cache then cache.catalog[name] = cached end
    end
    return cached or nil
end

local function ApplySlotVisual(slot, data, panel, cache)
    local rule = data.rule
    local texture = rule.showIcon and ResolveTexture(data, cache) or nil
    local iconSize = rule.iconSize > 0 and rule.iconSize or rule.fontSize
    local height = math.max(rule.fontSize + 8, texture ~= nil and (iconSize + 4) or 0)

    local style = table.concat({
        rule.fontType, rule.fontSize, rule.r, rule.g, rule.b,
        rule.outlineSize, rule.outlineR, rule.outlineG, rule.outlineB,
        tostring(rule.shadow), rule.shadowR, rule.shadowG, rule.shadowB, rule.textAlign,
    }, ":")
    if slot.style ~= style then
        local format = "<html" ..
            (rule.fontType ~= "Targeter" and (" fontname=\"" .. rule.fontType .. "\"") or "") ..
            " fontsize=\"" .. rule.fontSize .. "\"" ..
            " color=\"" .. ColorHex(rule.r, rule.g, rule.b) .. "\"" ..
            " outline=\"" .. rule.outlineSize .. "\"" ..
            " outlinecolor=\"" .. ColorHex(rule.outlineR, rule.outlineG, rule.outlineB) .. "\"" ..
            " shadow=\"" .. (rule.shadow and "1" or "0") .. "\"" ..
            " shadowcolor=\"" .. ColorHex(rule.shadowR, rule.shadowG, rule.shadowB) .. "\"" ..
            " alignx=\"center\" aligny=\"middle\"><r name=\"value\"/></html>"
        slot.text:SetFormat(A.Wide(format))
        slot.style = style
        slot.caption = nil
    end
    UpdateSlotCaption(slot, data)

    local iconOnLeft = rule.iconSide == 1
    local iconOffset = texture ~= nil and (iconSize + rule.iconGap) or 0
    UpdatePlacement(slot.root, {
        alignX = ({ WIDGET_ALIGN_LOW, WIDGET_ALIGN_CENTER, WIDGET_ALIGN_HIGH })[rule.textAlign],
        posX = rule.textAlign == 1 and iconOnLeft and iconOffset or 0,
        highPosX = rule.textAlign == 3 and not iconOnLeft and iconOffset or 0,
        sizeY = height,
    })
    slot.height = height

    UpdatePlacement(slot.icon, {
        alignX = iconOnLeft and WIDGET_ALIGN_LOW or WIDGET_ALIGN_HIGH,
        alignY = WIDGET_ALIGN_CENTER,
        posX = iconOnLeft and (-iconSize - rule.iconGap) or 0,
        highPosX = iconOnLeft and 0 or (-iconSize - rule.iconGap),
        sizeX = iconSize,
        sizeY = iconSize,
    })
    ShowWidget(slot.icon, texture ~= nil)
    slot.iconVisible = texture ~= nil

    if texture and slot.texture ~= texture then
        slot.icon:SetBackgroundTexture(texture)
        slot.texture = texture
    end
    if slot.opacity ~= rule.opacity then
        slot.root:SetFade(rule.opacity / 100)
        slot.opacity = rule.opacity
    end
    slot.data = data
end

local function LayoutPanel(panel)
    local y = 30
    for _, slot in ipairs(panel.slots) do
        if slot.data then
            UpdatePlacement(slot.root, {
                posY = panel.cfg.upward and (-y - slot.height) or y,
            })
            ShowWidget(slot.root, not positioning)
            y = y + slot.height + 4
        end
    end
    ShowWidget(panel.root, positioning or (panel.cfg.enabled ~= false and y > 30))
end

local function PlayEffect(slot, rule)
    local effect = rule.effect
    if effect == 0 then return end
    if effect == 1 or effect == 4 or effect == 5 or effect == 6 then
        pcall(function()
            slot.root:PlayFadeEffectSequence({
                { 0.35, rule.opacity / 100, effect == 4 and 350 or 800, EA_SYMMETRIC_FLASH },
                cycled = true,
            })
        end)
        slot.fadeAnimated = true
    elseif effect == 9 then
        local posX = slot.icon:GetPlacementPlain().posX
        pcall(function()
            slot.icon:PlayMoveEffectSequence({
                { { posX = posX, posY = -5 }, { posX = posX, posY = 5 }, 300 },
                { { posX = posX, posY = 5 }, { posX = posX, posY = -5 }, 300 },
                cycled = true,
            })
        end)
        slot.iconMotion = "move"
    elseif effect == 10 then
        local place = slot.icon:GetPlacementPlain()
        local posX, posY = place.posX, place.posY
        pcall(function()
            slot.icon:PlayMoveEffectSequence({
                { { posX = posX - 4, posY = posY }, { posX = posX + 4, posY = posY }, 90 },
                { { posX = posX + 4, posY = posY }, { posX = posX - 4, posY = posY }, 90 },
                cycled = true,
            })
        end)
        slot.iconMotion = "move"
    elseif effect == 11 then
        pcall(function()
            slot.icon:PlayRotationEffectSequence({
                { 0, math.pi * 2, 900, EA_MONOTONOUS_INCREASE },
                cycled = true,
            })
        end)
        slot.iconMotion = "rotate"
    else
        pcall(function()
            slot.text:PlayTextScaleEffectSequence({
                {
                    effect == 3 and 0.5 or effect == 8 and 1.3 or 0.85,
                    1,
                    effect == 7 and 220 or 450,
                    EA_SYMMETRIC_FLASH,
                },
                cycled = effect == 7,
            })
        end)
        slot.textScaled = true
    end
end

function Display.PlaySound(soundName, volume)
    local settings = A.Settings()
    if not settings or not soundSet[soundName] or not settings.enabled or not common.IsSoundEnabled() then
        return
    end
    if not soundGroup then
        soundGroup = common.GetAddonRelatedSoundGroup("AlertsSounds", true)
    end
    if not soundGroup then return end
    local sound = soundInstances[soundName]
    if not sound then
        local soundId = soundGroup:GetSound(soundName)
        if soundId then
            sound = common.CreateSound(soundId)
            soundInstances[soundName] = sound
        end
    end
    if sound then
        pcall(function() sound:Stop(true) end)
        pcall(function() sound:Play() end)
        local vol = math.max(1, math.min(100, tonumber(volume) or 100)) / 100
        pcall(function() sound:SetVolume(vol) end)
    end
end

function Display.Sync()
    local activePanelIds = {}
    local pending = {}
    local settings = A.Settings()
    if settings and settings.enabled and not A.unloading then
        for _, panelCfg in ipairs(settings.panels) do
            if positioning or panels[panelCfg.id] then
                activePanelIds[panelCfg.id] = true
                local panel = EnsurePanel(panelCfg)
                if panel and panel.root then
                    for _, slot in ipairs(panel.slots) do
                        if slot.data then
                            local rule = slot.data.rule
                            if panelCfg.enabled == false or not A.Contains(rule) or not rule.enabled or rule.textEnabled == false then
                                ResetSlot(slot)
                            elseif rule.panelId ~= panelCfg.id then
                                pending[#pending + 1] = {
                                    data = slot.data,
                                    ends = slot.ends,
                                    persistent = slot.persistent,
                                }
                                ResetSlot(slot)
                            else
                                ApplySlotVisual(slot, slot.data, panel)
                            end
                        end
                    end
                    LayoutPanel(panel)
                end
            end
        end
    end
    for panelId, panel in pairs(panels) do
        if not activePanelIds[panelId] then
            if settings and settings.enabled and not A.unloading then
                for _, slot in ipairs(panel.slots) do
                    if slot.data and A.Contains(slot.data.rule) then
                        pending[#pending + 1] = {
                            data = slot.data,
                            ends = slot.ends,
                            persistent = slot.persistent,
                        }
                    end
                end
            end
            DestroyPanel(panel)
            panels[panelId] = nil
        end
    end
    for _, item in ipairs(pending) do
        if not item.ends or NowMs() < item.ends then
            local _, shownSlot = Display.Show(item.data, not item.persistent, true)
            if shownSlot then
                shownSlot.ends = item.ends
            end
        end
    end
    SyncTimer()
end

local function CreateRow(parent, name, scope)
    local root = UI.New("AlertRow", parent, name, 0, 0, 1, 40, scope)
    if root then
        root:SetClipContent(false)
    end
    local text = root:GetChildChecked("Text", false)
    UI.SetTextLayout(text, nil, false)
    return {
        root = root,
        scope = scope,
        text = text,
        icon = root:GetChildChecked("Icon", false),
    }
end

SyncTimer = function()
    local needTimer = false
    for _, panel in pairs(panels) do
        for _, slot in ipairs(panel.slots) do
            if slot.data and slot.ends then
                needTimer = true
                break
            end
        end
        if needTimer then break end
    end
    if needTimer and not timerHandler then
        timerHandler = A.On("EVENT_SECOND_TIMER", function()
            local now = NowMs()
            local anyRemoved = false
            local cache = nil
            for _, panel in pairs(panels) do
                local panelChanged = false
                for _, slot in ipairs(panel.slots) do
                    if slot.ends and slot.ends <= now then
                        ResetSlot(slot)
                        anyRemoved = true
                        panelChanged = true
                    elseif slot.data and slot.countdownEnds then
                        slot.data.seconds = math.max(0, (slot.countdownEnds - now) / 1000)
                        if not slot.data.texture and slot.data.rule.showIcon then
                            if not cache then cache = { spells = {}, catalog = {} } end
                            local texture = ResolveTexture(slot.data, cache)
                            if (texture ~= nil) ~= slot.iconVisible then
                                local oldHeight = slot.height
                                ApplySlotVisual(slot, slot.data, panel, cache)
                                if slot.height ~= oldHeight then
                                    panelChanged = true
                                end
                            else
                                if texture and slot.texture ~= texture then
                                    slot.icon:SetBackgroundTexture(texture)
                                    slot.texture = texture
                                end
                                UpdateSlotCaption(slot, slot.data)
                            end
                        else
                            UpdateSlotCaption(slot, slot.data)
                        end
                    end
                end
                if panelChanged then LayoutPanel(panel) end
            end
            if anyRemoved then SyncTimer() end
        end)
    elseif not needTimer and timerHandler then
        common.UnRegisterEventHandler(timerHandler, "EVENT_SECOND_TIMER")
        timerHandler = nil
    end
end

function Display.Show(data, timingOverride, noSound)
    local settings = A.Settings()
    if not settings or not settings.enabled or A.unloading then
        return false
    end
    local rule = data.rule
    local panelCfg = settings.panels[1]
    for _, cfg in ipairs(settings.panels) do
        if cfg.id == rule.panelId then
            panelCfg = cfg
            break
        end
    end
    if not panelCfg or panelCfg.enabled == false then return false end
    if rule.sound and not noSound then
        Display.PlaySound(rule.soundName, rule.soundVolume)
    end
    if rule.textEnabled == false then return true end

    local panel = EnsurePanel(panelCfg)
    if not panel or not panel.root then return false end

    local slot = nil
    for _, item in ipairs(panel.slots) do
        if item.key == data.key then
            slot = item
            break
        end
    end
    if not slot then
        for _, item in ipairs(panel.slots) do
            if not item.data then
                slot = item
                break
            end
        end
    end
    if not slot and #panel.slots < panelCfg.maxLines then
        local index = #panel.slots + 1
        slot = CreateRow(panel.root, "AlertsAlertRow_" .. index, panel.scope .. ":row:" .. index)
        panel.slots[index] = slot
    end
    if not slot then
        for _, item in ipairs(panel.slots) do
            if not item.persistent and (not slot or item.ends < slot.ends) then
                slot = item
            end
        end
    end
    if not slot then return false end

    ResetSlot(slot)
    slot.key = data.key
    slot.persistent = rule.kind == "buff" and rule.persistent and not data.expire and not timingOverride
    slot.ends = not slot.persistent and (NowMs() + rule.duration * 1000) or nil
    local showSeconds =
        rule.kind == "buff" or
        (rule.kind == "casting" and ((rule[data.role .. "Appear"] or ""):find("{seconds}", 1, true) ~= nil))
    slot.countdownEnds =
        (not data.expire and showSeconds and (data.seconds or 0) > 0)
        and (NowMs() + data.seconds * 1000)
        or nil
    ApplySlotVisual(slot, data, panel)
    slot.root:Show(true)
    LayoutPanel(panel)
    PlayEffect(slot, rule)
    SyncTimer()
    return true, slot
end

function Display.Update(data)
    if data.rule.textEnabled == false then return false end
    for _, panel in pairs(panels) do
        for _, slot in ipairs(panel.slots) do
            if slot.key == data.key then
                slot.countdownEnds =
                    (not data.expire and (data.seconds or 0) > 0)
                    and (NowMs() + data.seconds * 1000)
                    or nil
                local oldHeight = slot.height
                ApplySlotVisual(slot, data, panel)
                if slot.height ~= oldHeight then LayoutPanel(panel) end
                return true
            end
        end
    end
    return false
end

local function RemoveMatching(predicate, value)
    local anyChanged = false
    for _, panel in pairs(panels) do
        local panelChanged = false
        for _, slot in ipairs(panel.slots) do
            if slot.data and predicate(slot, value) then
                ResetSlot(slot)
                panelChanged = true
            end
        end
        if panelChanged then
            LayoutPanel(panel)
            anyChanged = true
        end
    end
    if anyChanged then SyncTimer() end
end

local function KeyPredicate(slot, value)
    return slot.key == value
end

local function RulePredicate(slot, value)
    return slot.data.rule.id == value
end

local function UnitPredicate(slot, value)
    return slot.data.unitId == value
end

function Display.Remove(key)
    RemoveMatching(KeyPredicate, key)
end

function Display.RemoveRule(ruleId)
    RemoveMatching(RulePredicate, ruleId)
end

function Display.RemoveUnit(unitId)
    RemoveMatching(UnitPredicate, unitId)
end

function Display.Clear(preserve)
    if preserve ~= true then
        Display.ClosePreview()
        Display.SetPositioning(false)
    end
    if timerHandler then
        common.UnRegisterEventHandler(timerHandler, "EVENT_SECOND_TIMER")
        timerHandler = nil
    end
    for panelId, panel in pairs(panels) do
        if preserve == true and ValidWidget(panel.root) then
            for _, slot in ipairs(panel.slots) do
                ResetSlot(slot)
            end
            LayoutPanel(panel)
        else
            DestroyPanel(panel)
            panels[panelId] = nil
        end
    end
    for _, sound in pairs(soundInstances) do
        pcall(function() sound:Stop(true) end)
    end
    soundInstances = {}
    soundGroup = nil
end

function Display.Test(rule)
    local settings = A.Settings()
    if not settings or not settings.enabled then return end
    local isCasting = rule.kind == "casting"
    return Display.Show({
        key = "test:" .. tostring(rule.id),
        rule = rule,
        matchName = rule.matchName ~= "" and rule.matchName or A.T("example"),
        role = isCasting and (rule.castingEnemies and "enemy" or "ally") or "self",
        unit = isCasting and A.T("exampleMob") or A.Text(object.GetName(avatar.GetId())),
        seconds = 5,
        stacks = 3,
    }, true, false)
end

function Display.GetState()
    return panels
end

local function ClosePreview()
    if not previewState then return end
    if previewState.handle then
        pcall(DnD.Remove, previewState.handle)
    end
    UI.ClearScope(previewScope)
    previewState = nil
end
Display.ClosePreview = ClosePreview

function Display.IsPreviewOpen(rule)
    return previewState ~= nil and (not rule or previewState.rule == rule)
end

local function BuildPreviewData(rule)
    local isCasting = rule.kind == "casting"
    return {
        rule = rule,
        role = isCasting and (rule.castingEnemies and "enemy" or "ally") or "self",
        unit = A.T(isCasting and "exampleMob" or "exampleUnit"),
        matchName = rule.matchName ~= "" and rule.matchName or A.T("example"),
        seconds = 5,
        stacks = 3,
    }
end

local function RefreshPreviewInternal()
    if not previewState then return end
    local state = previewState
    if not ValidWidget(state.slot.root) then return end
    ApplySlotVisual(state.slot, BuildPreviewData(state.rule), nil, nil)
    state.slot.root:Show(true)
end

function Display.RefreshPreview(rule)
    if previewState and previewState.rule == rule then
        if rule.textEnabled == false then
            ClosePreview()
        else
            RefreshPreviewInternal()
        end
    end
end

function Display.OpenPreview(rule)
    ClosePreview()
    local settings = A.Settings()
    if not rule or rule.textEnabled == false or not A.Contains(rule) or not settings or not settings.enabled then
        return
    end
    local window = UI.Window()
    if not ValidWidget(window) or not window:IsVisible() then return end

    local parent = window:GetParent() or mainForm
    local root = UI.New("RoundedDarkPanel", parent, "AlertsLivePreview", 0, 0, 520, 124, previewScope)
    if not root then return end
    root:SetPlacementPlain({
        alignX = WIDGET_ALIGN_CENTER,
        alignY = WIDGET_ALIGN_CENTER,
        posX = 0,
        posY = 0,
        sizeX = 520,
        sizeY = 124,
    })
    root:SetPriority(300)
    root:SetTransparentInput(false)
    root:SetPickChildrenOnly(true)

    local handle = UI.New("Panel", root, "AlertsLivePreviewHandle", 0, 0, 520, 34, previewScope)
    if handle then
        handle:SetTransparentInput(false)
        handle:SetPickChildrenOnly(false)
    end
    UI.Label(handle, A.T("livePreview"), 16, 0, 450, 32, previewScope, "Title")
    UI.New("Divider", root, nil, 8, 33, 504, 1, previewScope)
    local close = UI.New("Close", root, "AlertsLivePreviewClose", 466, 6, 46, 28, previewScope)
    UI.Bind(close, function() ClosePreview() end)
    DnD.Init(root, handle, "Alerts.AlertLivePreview", true)

    local body = UI.New("Panel", root, "AlertsLivePreviewBody", 8, 40, 504, 76, previewScope)
    local slot = CreateRow(body, "AlertsPreviewRow", previewScope)
    slot.root:SetPlacementPlain({
        alignY = WIDGET_ALIGN_CENTER,
        posY = 0,
    })
    previewState = {
        root = root,
        handle = handle,
        rule = rule,
        slot = slot,
    }
    RefreshPreviewInternal()
end

function Display.SetPositioning(enable, contextWidget)
    local settings = A.Settings()
    if enable == true and (not settings or not settings.enabled or A.unloading) then
        enable = false
    end
    if positioning == enable then return end
    positioning = enable
    if positioning then
        ClosePreview()
        UI.PlacementFade("alertsPlacement", true, contextWidget)
    else
        UI.PlacementFade("alertsPlacement", false)
    end
    Display.Sync()
end

function Display.IsPositioning()
    return positioning
end

UI.OnScopeClear("modal", "AlertPositioning", function()
    if positioning then
        Display.SetPositioning(false)
    end
end)

A.On("EVENT_WIDGET_SHOW_CHANGED", function(event)
    if not previewState and not positioning then return end
    local window = UI.Window()
    if ValidWidget(window) and event.widget and window:IsEqual(event.widget) and not window:IsVisible() then
        ClosePreview()
        Display.SetPositioning(false)
    end
end)

A.OnUnload("AlertDisplay", function()
    ClosePreview()
    Display.Clear()
end)
