local ADDON_NAME = "BossMarkers"
local CONFIG_SECTION = "BossMarkers"

local MARKER_IDS = {
	"1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12",
	"r", "b", "g", "p", "y", "o",
}

local MARKER_INDEX = {}
for i = 1, #MARKER_IDS do
	MARKER_INDEX[MARKER_IDS[i]] = i
end

local COLOR_MARKER_NAMES = {
	r = "красный",
	b = "синий",
	g = "зелёный",
	p = "фиолетовый",
	y = "жёлтый",
	o = "оранжевый",
}

local STYLES = {}
for i = 1, 12 do
	STYLES[tostring(i)] = {
		beam = { r = 1.0, g = 1.0, b = 1.0, a = 0.95 },
		badge = { r = 1.0, g = 1.0, b = 1.0, a = 1.0 },
		digit = i,
		digitColor = { r = 0.04, g = 0.04, b = 0.04, a = 1.0 },
	}
end
STYLES.r = {
	beam = { r = 1.0, g = 0.16, b = 0.16, a = 0.95 },
	badge = { r = 1.0, g = 0.22, b = 0.22, a = 1.0 },
}
STYLES.b = {
	beam = { r = 0.18, g = 0.50, b = 1.0, a = 0.95 },
	badge = { r = 0.28, g = 0.62, b = 1.0, a = 1.0 },
}
STYLES.g = {
	beam = { r = 0.18, g = 0.90, b = 0.30, a = 0.95 },
	badge = { r = 0.25, g = 1.0, b = 0.40, a = 1.0 },
}
STYLES.p = {
	beam = { r = 0.65, g = 0.25, b = 1.0, a = 0.95 },
	badge = { r = 0.74, g = 0.38, b = 1.0, a = 1.0 },
}
STYLES.y = {
	beam = { r = 1.0, g = 0.90, b = 0.15, a = 0.95 },
	badge = { r = 1.0, g = 0.95, b = 0.30, a = 1.0 },
}
STYLES.o = {
	beam = { r = 1.0, g = 0.50, b = 0.05, a = 0.95 },
	badge = { r = 1.0, g = 0.58, b = 0.15, a = 1.0 },
}

local MARKER_SIZE = { sizeX = 1.2, sizeY = 4.8 }
local CUT_DISTANCE = 250
local MIN_SIZE_LIMIT = 0.5
local MAX_SIZE_LIMIT = 2.0

local SHARE_PREFIX = "BMS1"
local BASE64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local BASE64_LOOKUP = {}
for i = 1, #BASE64_ALPHABET do
	BASE64_LOOKUP[string.sub(BASE64_ALPHABET, i, i)] = i - 1
end
local COORD_BITS = 19
local COORD_SCALE = 10
local COORD_OFFSET = 262144
local COORD_MAX = 524287
local MARKER_BITS = 5 + COORD_BITS * 3

local addonForm = nil
local templateDesc = nil
local wtControl3D = nil
local storage = nil
local activeWidgets = {}
local sharePanel = nil
local shareCode = nil
local refreshCall = nil
local retryCall = nil
local retryCount = 0
local initialized = false

local RefreshMarkers
local ScheduleRefresh
local ScheduleRetry
local Init

local function LogInfo(message)
	common.LogInfo(ADDON_NAME, tostring(message))
end

local function LogError(message)
	common.LogError(ADDON_NAME, tostring(message))
end

local function Notify(message, level)
	pcall(function()
		userMods.SendSelfChatMessage(userMods.ToWString(message), level or "notice")
	end)
end

local function GetMarkerLabel(id)
	local colorName = COLOR_MARKER_NAMES[id]
	if colorName then
		return id .. " (" .. colorName .. ")"
	end
	return id
end

local function ToPlainZoneString(value)
	if type(value) == "string" then
		if value ~= "" then
			return value
		end
		return nil
	end
	if value == nil then
		return nil
	end
	local ok, plain = pcall(function()
		return userMods.FromWString(value)
	end)
	if ok and type(plain) == "string" and plain ~= "" then
		return plain
	end
	return nil
end

local function GetZoneKey()
	local diagnostics = {}
	local ok, zoneInfo = pcall(function()
		return cartographer.GetCurrentZoneInfo()
	end)
	if ok and type(zoneInfo) == "table" then
		local name = ToPlainZoneString(zoneInfo.sysZoneName)
		if name then
			return name
		end
		diagnostics[#diagnostics + 1] = "sysZoneName=" .. tostring(zoneInfo.sysZoneName) .. "(" .. type(zoneInfo.sysZoneName) .. ")"
		if zoneInfo.zonesMapId ~= nil then
			local okMap, mapInfo = pcall(function()
				return cartographer.GetZonesMapInfo(zoneInfo.zonesMapId)
			end)
			if okMap and type(mapInfo) == "table" then
				name = ToPlainZoneString(mapInfo.sysName)
				if name then
					return name
				end
			end
		end
		name = ToPlainZoneString(zoneInfo.zoneName)
		if name then
			return name
		end
	else
		diagnostics[#diagnostics + 1] = "zoneInfo=" .. type(zoneInfo) .. (ok and "" or (":" .. tostring(zoneInfo)))
	end

	local okCurMap, currentMap = pcall(function()
		return cartographer.GetCurrentMapInfo()
	end)
	if okCurMap and type(currentMap) == "table" then
		local name = ToPlainZoneString(currentMap.zoneSysName) or ToPlainZoneString(currentMap.mapSysName)
		if name then
			return name
		end
		diagnostics[#diagnostics + 1] = "currentMap=no sys name"
	else
		diagnostics[#diagnostics + 1] = "currentMap=" .. type(currentMap) .. (okCurMap and "" or (":" .. tostring(currentMap)))
	end

	if avatar.IsExist() then
		local okId, avatarId = pcall(function()
			return avatar.GetId()
		end)
		if okId and avatarId ~= nil then
			local okZonesMap, zonesMapId = pcall(function()
				return unit.GetZonesMapId(avatarId)
			end)
			if okZonesMap and zonesMapId ~= nil then
				local okMapInfo, mapInfo = pcall(function()
					return cartographer.GetZonesMapInfo(zonesMapId)
				end)
				if okMapInfo and type(mapInfo) == "table" then
					local name = ToPlainZoneString(mapInfo.sysName)
					if name then
						return name
					end
				end
			end
		end
	end

	LogInfo("Could not determine current zone: " .. table.concat(diagnostics, ", "))
	return nil
end

local function LoadStorage()
	local cfg = userMods.GetGlobalConfigSection(CONFIG_SECTION)
	if type(cfg) ~= "table" then
		cfg = {}
	end
	if type(cfg.zones) ~= "table" then
		cfg.zones = {}
	end
	storage = cfg
end

local function SaveStorage()
	if storage then
		userMods.SetGlobalConfigSection(CONFIG_SECTION, storage)
	end
end

local function GetZoneMarkers(zone, create)
	if not storage then
		LoadStorage()
	end
	local zoneMarkers = storage.zones[zone]
	if type(zoneMarkers) ~= "table" then
		if not create then
			return nil
		end
		zoneMarkers = {}
		storage.zones[zone] = zoneMarkers
	end
	return zoneMarkers
end

local function ResolveMainForm()
	if not addonForm then
		if mainForm then
			addonForm = mainForm
		else
			addonForm = common.GetAddonMainForm(ADDON_NAME)
		end
	end
	return addonForm
end

local function ResolveTemplate()
	if templateDesc then
		return templateDesc
	end
	local form = ResolveMainForm()
	if not form then
		return nil
	end
	local templateWidget = form:GetChildUnchecked("MarkerTemplate", false)
	if templateWidget then
		templateDesc = templateWidget:GetWidgetDesc()
	end
	return templateDesc
end

local function ResolveControl3D()
	if wtControl3D then
		return wtControl3D
	end
	if not stateMainForm then
		return nil
	end
	local mainAddonForm = stateMainForm:GetChildUnchecked("MainAddonMainForm", false)
	if not mainAddonForm then
		return nil
	end
	wtControl3D = mainAddonForm:GetChildUnchecked("MainScreenControl3D", false)
	return wtControl3D
end

local function ResolveSharePanel()
	local form = ResolveMainForm()
	if not form then
		return nil, nil
	end
	if not sharePanel then
		sharePanel = form:GetChildUnchecked("SharePanel", false)
		if sharePanel then
			shareCode = sharePanel:GetChildUnchecked("ShareCode", true)
		end
	end
	return sharePanel, shareCode
end

local function ShowShareCode(code)
	local panel, edit = ResolveSharePanel()
	if not panel or not edit then
		return false
	end
	local ok = pcall(function()
		edit:SetText(userMods.ToWString(code))
		panel:Show(true)
		edit:SetFocus(true)
	end)
	return ok
end

local function HideSharePanel()
	local panel = ResolveSharePanel()
	if panel then
		panel:Show(false)
	end
end

local function OnShareEsc()
	HideSharePanel()
end

local function DestroyActiveWidget(id)
	local widget = activeWidgets[id]
	if not widget then
		return
	end
	activeWidgets[id] = nil
	local control3D = ResolveControl3D()
	if control3D then
		pcall(function()
			control3D:RemoveWidget3D(widget)
		end)
	end
	pcall(function()
		widget:DestroyWidget()
	end)
end

local function ClearActiveWidgets()
	local ids = {}
	for id in pairs(activeWidgets) do
		ids[#ids + 1] = id
	end
	for _, id in ipairs(ids) do
		DestroyActiveWidget(id)
	end
end

local function ApplyStyle(widget, id)
	local style = STYLES[id]
	if not style then
		return
	end
	widget:SetBackgroundColor(style.beam)

	local badge = widget:GetChildUnchecked("Badge", false)
	if badge then
		badge:SetBackgroundColor(style.badge)
	end

	for i = 1, 12 do
		local digit = widget:GetChildUnchecked("Digit" .. tostring(i), false)
		if digit then
			digit:Show(style.digit == i)
			if style.digitColor then
				digit:SetBackgroundColor(style.digitColor)
			end
		end
	end
end

local function CreateMarkerWidget(id, marker)
	local control3D = ResolveControl3D()
	local desc = ResolveTemplate()
	local form = ResolveMainForm()
	if not control3D or not desc or not form then
		LogError(string.format(
			"Marker UI is not ready: control3D=%s template=%s form=%s",
			tostring(control3D ~= nil),
			tostring(desc ~= nil),
			tostring(form ~= nil)
		))
		return nil
	end

	local okCreate, widget = pcall(function()
		return form:CreateChildByDesc(desc)
	end)
	if not okCreate or not widget then
		LogError("CreateChildByDesc failed: " .. tostring(widget))
		return nil
	end

	ApplyStyle(widget, id)

	local pos = { posX = marker.posX, posY = marker.posY, posZ = marker.posZ }
	local okAdd, addError = pcall(function()
		control3D:AddWidget3D(
			widget,
			MARKER_SIZE,
			pos,
			false,
			false,
			CUT_DISTANCE,
			WIDGET_3D_BIND_POINT_HIGH,
			MIN_SIZE_LIMIT,
			MAX_SIZE_LIMIT
		)
		control3D:SetWidget3DVisibleUnattached(widget, true)
		widget:Show(true)
	end)
	if not okAdd then
		LogError("AddWidget3D failed: " .. tostring(addError))
		pcall(function()
			widget:DestroyWidget()
		end)
		return nil
	end

	activeWidgets[id] = widget
	return widget
end

local function ShowMarker(id, marker)
	local widget = activeWidgets[id]
	if widget then
		local control3D = ResolveControl3D()
		if control3D then
			local ok = pcall(function()
				control3D:SetWidget3DPos(widget, { posX = marker.posX, posY = marker.posY, posZ = marker.posZ })
				control3D:SetWidget3DVisibleUnattached(widget, true)
				widget:Show(true)
			end)
			if ok then
				return widget
			end
		end
		DestroyActiveWidget(id)
	end
	return CreateMarkerWidget(id, marker)
end

RefreshMarkers = function()
	ClearActiveWidgets()
	if not avatar.IsExist() then
		return
	end
	local zone = GetZoneKey()
	if not zone then
		LogInfo("Current zone is not available yet")
		ScheduleRetry()
		return
	end
	local zoneMarkers = GetZoneMarkers(zone, false)
	if not zoneMarkers then
		return
	end

	local control3D = ResolveControl3D()
	local desc = ResolveTemplate()
	local form = ResolveMainForm()
	if not control3D or not desc or not form then
		ScheduleRetry()
		return
	end
	retryCount = 0

	for _, id in ipairs(MARKER_IDS) do
		local marker = zoneMarkers[id]
		if type(marker) == "table"
			and type(marker.posX) == "number"
			and type(marker.posY) == "number"
			and type(marker.posZ) == "number"
		then
			ShowMarker(id, marker)
		end
	end
end

ScheduleRefresh = function(delayMs)
	if refreshCall then
		common.CancelDelayedCall(refreshCall)
		refreshCall = nil
	end
	refreshCall = common.DelayedCall(delayMs, function()
		refreshCall = nil
		RefreshMarkers()
	end)
end

ScheduleRetry = function()
	if retryCall or retryCount >= 10 then
		return
	end
	retryCount = retryCount + 1
	retryCall = common.DelayedCall(1000, function()
		retryCall = nil
		RefreshMarkers()
	end)
end

local function Base64Encode(bytes)
	local out = {}
	local i = 1
	local count = #bytes
	while i <= count do
		local b1 = bytes[i] or 0
		local b2 = bytes[i + 1] or 0
		local b3 = bytes[i + 2] or 0
		local value = b1 * 65536 + b2 * 256 + b3
		local c1 = math.floor(value / 262144) % 64
		local c2 = math.floor(value / 4096) % 64
		local c3 = math.floor(value / 64) % 64
		local c4 = value % 64
		out[#out + 1] = string.sub(BASE64_ALPHABET, c1 + 1, c1 + 1)
		out[#out + 1] = string.sub(BASE64_ALPHABET, c2 + 1, c2 + 1)
		if i + 1 <= count then
			out[#out + 1] = string.sub(BASE64_ALPHABET, c3 + 1, c3 + 1)
		end
		if i + 2 <= count then
			out[#out + 1] = string.sub(BASE64_ALPHABET, c4 + 1, c4 + 1)
		end
		i = i + 3
	end
	return table.concat(out)
end

local function Base64Decode(str)
	local bytes = {}
	local i = 1
	local count = #str
	while i <= count do
		local v1 = BASE64_LOOKUP[string.sub(str, i, i)]
		local v2 = BASE64_LOOKUP[string.sub(str, i + 1, i + 1)]
		local v3 = BASE64_LOOKUP[string.sub(str, i + 2, i + 2)]
		local v4 = BASE64_LOOKUP[string.sub(str, i + 3, i + 3)]
		if not v1 or not v2 then
			return nil
		end
		local value = v1 * 262144 + v2 * 4096 + (v3 or 0) * 64 + (v4 or 0)
		bytes[#bytes + 1] = math.floor(value / 65536) % 256
		if v3 then
			bytes[#bytes + 1] = math.floor(value / 256) % 256
		end
		if v4 then
			bytes[#bytes + 1] = value % 256
		end
		i = i + 4
	end
	return bytes
end

local function QuantizeCoord(value)
	local q = math.floor(value * COORD_SCALE + 0.5) + COORD_OFFSET
	if q < 0 then
		q = 0
	elseif q > COORD_MAX then
		q = COORD_MAX
	end
	return q
end

local function DequantizeCoord(value)
	return (value - COORD_OFFSET) / COORD_SCALE
end

local function PackMarkers(entries)
	local bytes = {}
	local bitBuf = 0
	local bitCount = 0

	local function PutBits(value, bits)
		bitBuf = bitBuf + value * (2 ^ bitCount)
		bitCount = bitCount + bits
		while bitCount >= 8 do
			bytes[#bytes + 1] = bitBuf % 256
			bitBuf = math.floor(bitBuf / 256)
			bitCount = bitCount - 8
		end
	end

	for _, entry in ipairs(entries) do
		local index = MARKER_INDEX[entry.id]
		if index then
			PutBits(index - 1, 5)
			PutBits(QuantizeCoord(entry.marker.posX), COORD_BITS)
			PutBits(QuantizeCoord(entry.marker.posY), COORD_BITS)
			PutBits(QuantizeCoord(entry.marker.posZ), COORD_BITS)
		end
	end
	if bitCount > 0 then
		bytes[#bytes + 1] = bitBuf % 256
	end
	return Base64Encode(bytes)
end

local function UnpackMarkers(data)
	local bytes = Base64Decode(data)
	if not bytes or #bytes == 0 then
		return nil
	end
	local index = 1
	local bitBuf = 0
	local bitCount = 0

	local function GetBits(bits)
		while bitCount < bits do
			local b = bytes[index]
			if not b then
				return nil
			end
			index = index + 1
			bitBuf = bitBuf + b * (2 ^ bitCount)
			bitCount = bitCount + 8
		end
		local value = bitBuf % (2 ^ bits)
		bitBuf = math.floor(bitBuf / (2 ^ bits))
		bitCount = bitCount - bits
		return value
	end

	local totalBits = #bytes * 8
	local bitsRead = 0
	local result = {}
	while totalBits - bitsRead >= MARKER_BITS do
		local idCode = GetBits(5)
		local qx = GetBits(COORD_BITS)
		local qy = GetBits(COORD_BITS)
		local qz = GetBits(COORD_BITS)
		if not idCode or not qx or not qy or not qz then
			return nil
		end
		bitsRead = bitsRead + MARKER_BITS
		local id = MARKER_IDS[idCode + 1]
		if not id then
			return nil
		end
		result[id] = {
			posX = DequantizeCoord(qx),
			posY = DequantizeCoord(qy),
			posZ = DequantizeCoord(qz),
		}
	end
	return result
end

local function ApplySharedMarkers(zoneName, mode, markers)
	if not storage then
		LoadStorage()
	end
	if mode == "A" then
		storage.zones[zoneName] = {}
	end
	local zoneMarkers = GetZoneMarkers(zoneName, true)
	local count = 0
	for _, id in ipairs(MARKER_IDS) do
		local marker = markers[id]
		if marker then
			zoneMarkers[id] = marker
			count = count + 1
		end
	end
	SaveStorage()

	if GetZoneKey() == zoneName then
		RefreshMarkers()
	end
	Notify(string.format("Получены маркеры BossMarkers: %d шт. (зона %s)", count, zoneName), "notice")
end

local function ParseMarkerId(value)
	if type(value) ~= "string" then
		return nil
	end
	local lower = string.lower(value)
	local numberId = tonumber(lower)
	if numberId then
		if numberId ~= math.floor(numberId) or numberId < 1 or numberId > 12 then
			return nil
		end
		return tostring(math.floor(numberId))
	end
	if COLOR_MARKER_NAMES[lower] then
		return lower
	end
	return nil
end

local function ParseShareIds(value)
	if type(value) ~= "string" then
		return nil, false
	end
	local lower = string.lower(value)
	if lower == "all" then
		return MARKER_IDS, true
	end
	local first, last = string.match(lower, "^(%d+)%-(%d+)$")
	if first then
		first = tonumber(first)
		last = tonumber(last)
		if not first or not last or first > last or first < 1 or last > 12 then
			return nil, false
		end
		local ids = {}
		for i = first, last do
			ids[#ids + 1] = tostring(i)
		end
		return ids, false
	end
	local id = ParseMarkerId(value)
	if id then
		return { id }, false
	end
	return nil, false
end

local function ShowHelp()
	Notify("BossMarkers: /bm add 1..12 - цифровой маркер (белый луч, черная цифра)", "notice")
	Notify("BossMarkers: /bm add r|b|g|p|y|o - цветной маркер", "notice")
	Notify("BossMarkers: r - красный, b - синий, g - зелёный, p - фиолетовый, y - жёлтый, o - оранжевый", "notice")
	Notify("BossMarkers: /bm share <id>, /bm share 1-12, /bm share all - поделиться маркерами", "notice")
	Notify("BossMarkers: /bm add <id> X Y Z, /bm del <id>, /bm clear, /bm list", "notice")
end

local function DoAdd(tokens)
	local id = ParseMarkerId(tokens[2])
	if not id then
		Notify("Укажите маркер: 1..12 или r, b, g, p, y, o. Например: /bm add 1", "error")
		return
	end

	local pos = nil
	if tokens[3] or tokens[4] or tokens[5] then
		local x = tonumber(tokens[3])
		local y = tonumber(tokens[4])
		local z = tonumber(tokens[5])
		if not x or not y or not z then
			Notify("Координаты должны быть числами: /bm add 1 X Y Z", "error")
			return
		end
		pos = { posX = x, posY = y, posZ = z }
	else
		if not avatar.IsExist() then
			Notify("Персонаж ещё не создан", "error")
			return
		end
		local avatarPos = avatar.GetPos()
		pos = { posX = avatarPos.posX, posY = avatarPos.posY, posZ = avatarPos.posZ }
	end

	local zone = GetZoneKey()
	if not zone then
		Notify("Не удалось определить текущую зону", "error")
		return
	end

	local zoneMarkers = GetZoneMarkers(zone, true)
	zoneMarkers[id] = pos
	SaveStorage()

	local widget = ShowMarker(id, pos)
	if not widget then
		Notify("Маркер сохранён, но пока не отображается: интерфейс ещё не готов", "warning")
		ScheduleRetry()
	else
		Notify(string.format("Маркер %s установлен: X=%.1f Y=%.1f Z=%.1f", GetMarkerLabel(id), pos.posX, pos.posY, pos.posZ), "notice")
		LogInfo(string.format("Marker %s set at %.3f %.3f %.3f in %s", id, pos.posX, pos.posY, pos.posZ, zone))
	end
end

local function DoDel(tokens)
	local id = ParseMarkerId(tokens[2])
	if not id then
		Notify("Укажите маркер: 1..12 или r, b, g, p, y, o. Например: /bm del 1", "error")
		return
	end
	local zone = GetZoneKey()
	if not zone then
		Notify("Не удалось определить текущую зону", "error")
		return
	end
	local zoneMarkers = GetZoneMarkers(zone, false)
	if zoneMarkers and zoneMarkers[id] then
		zoneMarkers[id] = nil
		SaveStorage()
		DestroyActiveWidget(id)
		Notify("Маркер " .. GetMarkerLabel(id) .. " удалён", "notice")
	else
		Notify("Маркер " .. GetMarkerLabel(id) .. " не найден", "warning")
	end
end

local function DoClear()
	local zone = GetZoneKey()
	if not zone then
		Notify("Не удалось определить текущую зону", "error")
		return
	end
	if storage and storage.zones[zone] then
		storage.zones[zone] = nil
		SaveStorage()
	end
	ClearActiveWidgets()
	Notify("Все маркеры в текущей зоне удалены", "notice")
end

local function DoList()
	local zone = GetZoneKey()
	if not zone then
		Notify("Не удалось определить текущую зону", "error")
		return
	end
	local zoneMarkers = GetZoneMarkers(zone, false)
	local found = false
	for _, id in ipairs(MARKER_IDS) do
		local marker = zoneMarkers and zoneMarkers[id]
		if type(marker) == "table" and type(marker.posX) == "number" then
			found = true
			Notify(string.format("Маркер %s: X=%.1f Y=%.1f Z=%.1f", GetMarkerLabel(id), marker.posX, marker.posY, marker.posZ), "message")
		end
	end
	if not found then
		Notify("В текущей зоне маркеров нет", "message")
	end
end

local function DoShare(tokens)
	local ids, isAll = ParseShareIds(tokens[2])
	if not ids then
		Notify("Укажите: /bm share 1..12, /bm share 1-12, /bm share r|b|g|p|y|o или /bm share all", "error")
		return
	end

	local zone = GetZoneKey()
	if not zone then
		Notify("Не удалось определить текущую зону", "error")
		return
	end
	local zoneMarkers = GetZoneMarkers(zone, false)
	local entries = {}
	if zoneMarkers then
		for _, id in ipairs(ids) do
			local marker = zoneMarkers[id]
			if type(marker) == "table"
				and type(marker.posX) == "number"
				and type(marker.posY) == "number"
				and type(marker.posZ) == "number"
			then
				entries[#entries + 1] = { id = id, marker = marker }
			end
		end
	end
	if #entries == 0 then
		Notify("Нечего отправить: в текущей зоне нет выбранных маркеров", "warning")
		return
	end

	local mode = isAll and "A" or "M"
	local code = SHARE_PREFIX .. "|" .. zone .. "|" .. mode .. "|" .. PackMarkers(entries)
	if ShowShareCode(code) then
		Notify("Код маркеров показан в окне: Ctrl+A, затем Ctrl+C - скопировать. Esc - закрыть.", "notice")
	else
		Notify("Не удалось открыть окно копирования. Код маркеров:", "warning")
		Notify(code, "message")
	end
	LogInfo("Share code: " .. code)
end

local function OnSlashCommand(params)
	if not initialized then
		Init()
	end
	local text = userMods.FromWString(params.text)
	if type(text) ~= "string" then
		return
	end
	local body = string.match(text, "^[/\\]bm%s*(.*)$")
	if not body then
		return
	end

	local tokens = {}
	for token in string.gmatch(body, "%S+") do
		tokens[#tokens + 1] = token
	end
	local command = string.lower(tokens[1] or "")

	if command == "add" then
		DoAdd(tokens)
	elseif command == "del" or command == "remove" or command == "delete" then
		DoDel(tokens)
	elseif command == "clear" then
		DoClear()
	elseif command == "list" then
		DoList()
	elseif command == "share" then
		DoShare(tokens)
	elseif command == "help" or command == "" then
		ShowHelp()
	else
		Notify("Неизвестная команда. Введите /bm help", "error")
	end
end

local function OnChatMessage(params)
	local chatType = params.chatType
	if chatType ~= CHAT_TYPE_PARTY and chatType ~= CHAT_TYPE_RAID and chatType ~= CHAT_TYPE_WHISPER then
		return
	end
	local text = userMods.FromWString(params.msg)
	if type(text) ~= "string" then
		return
	end
	local zoneName, mode, data = string.match(text, "BMS1|([^|%s]+)|([AM])|([A-Za-z0-9%-%_]+)")
	if not zoneName then
		return
	end
	local markers = UnpackMarkers(data)
	if not markers or next(markers) == nil then
		return
	end
	if not initialized then
		Init()
	end
	ApplySharedMarkers(zoneName, mode, markers)
end

local function OnAvatarCreated()
	retryCount = 0
	ScheduleRefresh(250)
end

local function OnZoneChanged()
	if not initialized then
		Init()
	end
	retryCount = 0
	ScheduleRefresh(150)
end

local function OnUiReloaded()
	wtControl3D = nil
	templateDesc = nil
	addonForm = nil
	sharePanel = nil
	shareCode = nil
	activeWidgets = {}
	if not initialized then
		Init()
	end
	retryCount = 0
	ScheduleRefresh(300)
end

Init = function()
	if initialized then
		if avatar.IsExist() then
			ScheduleRefresh(100)
		end
		return
	end
	initialized = true
	LoadStorage()
	ResolveMainForm()
	ResolveTemplate()

	common.RegisterEventHandler(OnAvatarCreated, "EVENT_AVATAR_CREATED")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_ZONE_CHANGED")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_MAP_INFO_AVAILABLE")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_MAP_CHANGED")
	common.RegisterEventHandler(OnUiReloaded, "EVENT_UI_RELOADED")
	common.RegisterEventHandler(OnChatMessage, "EVENT_CHAT_MESSAGE")
	common.RegisterReactionHandler(OnShareEsc, "BossMarkersShareEsc")

	LogInfo("Initialized")
	if avatar.IsExist() then
		retryCount = 0
		ScheduleRefresh(250)
	end
end

common.RegisterEventHandler(OnSlashCommand, "EVENT_UNKNOWN_SLASH_COMMAND")
Init()
