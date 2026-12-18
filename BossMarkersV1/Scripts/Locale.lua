-- BossMarkers: localization strings for Russian and English.

local Locale = {}

local STRINGS = {
    ru = {
        shareTitle = "Код маркеров: Ctrl+A, затем Ctrl+C — скопировать, Esc — закрыть.",
        shareNoEnabledMarkers = "В элементе нет включённых маркеров для отправки.",
        shareBuildFailed = "Не удалось сформировать код маркеров.",
        shareCodeForElement = "Код элемента «%s» показан. Ctrl+A, затем Ctrl+C — скопировать, Esc — закрыть.",
        shareOpenFailed = "Не удалось открыть окно с кодом. Код маркеров:",
        shareCodeShown = "Код показан. Ctrl+A, затем Ctrl+C — скопировать, Esc — закрыть.",

        errorEmptyName = "Укажите название элемента.",
        errorNameTooLong = "Название элемента слишком длинное.",
        errorDuplicateName = "Элемент с таким названием уже существует.",
        errorNoMarkers = "В текущей зоне нет расставленных маркеров.",
        errorNoZone = "Не удалось определить текущую зону.",
        errorNotLoaded = "Данные аддона ещё не загружены.",
        errorNotFound = "Элемент не найден.",
        errorSaveFailed = "Не удалось сохранить элемент.",

        inGameOnlySave = "Сохранить маркеры можно только находясь в игре.",
        elementSaved = "Элемент «%s» сохранён: маркеров — %d.",
        elementLoaded = "Элемент «%s» загружен: маркеров — %d.",
        activeElementDisabled = "Активный элемент отключён. Текущий набор — черновик.",
        draftCleared = "Черновик очищен.",
        draftEmpty = "В черновике текущей зоны нет маркеров.",
        elementRenamed = "Элемент переименован в «%s».",
        markerRemovedFromElement = "Маркер удалён из элемента.",
        markerSaveFailed = "Не удалось сохранить маркер.",

        helpAdd = "/bm add 1..12 или r,b,g,p,y,o [X Y Z] — поставить маркер (без координат — на месте персонажа)",
        helpDelClear = "/bm del <id> — удалить маркер, /bm clear — очистить текущий набор, /bm list — показать маркеры",
        helpSave = "/bm save <название> — сохранить текущие маркеры как элемент",
        helpShare = "/bm share <id> | 1-12 | all — показать код для отправки. Интерфейс: /boo → BossMarkers",

        addInvalidMarker = "Неверный маркер: 1..12 или r, b, g, p, y, o. Пример: /bm add 1",
        addInvalidCoords = "Координаты должны быть числами: /bm add 1 X Y Z",
        characterNotInGame = "Персонаж ещё не в игре.",
        markerSet = "Маркер %s установлен: X=%.1f Y=%.1f Z=%.1f",
        delInvalidMarker = "Неверный маркер: 1..12 или r, b, g, p, y, o. Пример: /bm del 1",
        markerDeleted = "Маркер %s удалён",
        markerNotFound = "Маркер %s не найден",
        allMarkersCleared = "Все маркеры в текущем наборе очищены.",
        activeElement = "Активный элемент: %s",
        markerLine = "Маркер %s: X=%.1f Y=%.1f Z=%.1f",
        shareSelectionHelp = "Выбор маркеров: /bm share 1..12, /bm share 1-12, /bm share r|b|g|p|y|o или /bm share all",
        nothingToShare = "Нечего отправлять: в текущей зоне нет выбранных маркеров.",
        markersZoneName = "Маркеры: %s",
        unknownCommand = "Неизвестная команда. Введите /bm help",

        receivedSavedLoaded = "Элемент «%s» сохранён и загружен.",
        receivedOverwrittenLoaded = "Элемент «%s» перезаписан и загружен.",
        receivedDraftLoaded = "Маркеры (%d) загружены в черновик: %s.",
        sharedSuffix = "получено",
        sharedFallbackName = "%s — получено",
        markersDefaultName = "Маркеры",

        zonePrefix = "Зона: ",
        noMarkers = "В маркерах элемента пока ничего нет",
        placeholder = "Черновик текущей зоны. Выберите элемент слева или создайте новый из текущих маркеров.",
        actionLoad = "Загрузить",
        actionClear = "Очистить",
        actionShare = "Поделиться",
        actionSave = "Сохранить",
        actionCancel = "Отмена",
        actionClose = "Закрыть",
        actionCreate = "Создать",
        actionDelete = "Удалить",
        actionRename = "Переименовать",
        actionOverwrite = "Перезаписать",
        actionSaveAs = "Сохранить как",
        actionDeleteMarker = "Удалить маркер",
        elementsTitle = "Элементы",
        elementsNameTitle = "Название элемента",
        markersTitle = "Маркеры",

        settingsTitle = "Настройки",
        settingsReceivePrivate = "Получать коды маркеров из личных сообщений",
        settingsReceiveParty = "Получать коды маркеров из чата отряда и рейда",

        dialogTitle = "Общие маркеры",
        dialogBody = "Вы хотите сохранить маркеры?",
        markersCountPrefix = "Маркеров: ",
        conflictTitle = "Элемент уже существует",
        conflictBody = "Элемент «%s» уже есть в списке. Что сделать с полученными маркерами?",
        saveAsLabel = "Введите новое имя элемента:",
        saveAsError = "Не удалось сохранить элемент под этим именем.",
    },
    en = {
        shareTitle = "Marker code: Ctrl+A, then Ctrl+C to copy, Esc to close.",
        shareNoEnabledMarkers = "The element has no enabled markers to share.",
        shareBuildFailed = "Could not build the marker code.",
        shareCodeForElement = "Code for element \"%s\" is shown. Ctrl+A, then Ctrl+C to copy, Esc to close.",
        shareOpenFailed = "Could not open the code window. Marker code:",
        shareCodeShown = "Code is shown. Ctrl+A, then Ctrl+C to copy, Esc to close.",

        errorEmptyName = "Enter an element name.",
        errorNameTooLong = "The element name is too long.",
        errorDuplicateName = "An element with this name already exists.",
        errorNoMarkers = "There are no placed markers in the current zone.",
        errorNoZone = "Could not determine the current zone.",
        errorNotLoaded = "Addon data is not loaded yet.",
        errorNotFound = "Element not found.",
        errorSaveFailed = "Could not save the element.",

        inGameOnlySave = "Markers can only be saved while in game.",
        elementSaved = "Element \"%s\" saved: %d markers.",
        elementLoaded = "Element \"%s\" loaded: %d markers.",
        activeElementDisabled = "Active element disabled. Using the zone draft.",
        draftCleared = "Draft cleared.",
        draftEmpty = "There are no markers in the current zone draft.",
        elementRenamed = "Element renamed to \"%s\".",
        markerRemovedFromElement = "Marker removed from the element.",
        markerSaveFailed = "Could not save the marker.",

        helpAdd = "/bm add 1..12 or r,b,g,p,y,o [X Y Z] — place a marker (without coordinates — at the character)",
        helpDelClear = "/bm del <id> — delete a marker, /bm clear — clear the current set, /bm list — list markers",
        helpSave = "/bm save <name> — save current markers as an element",
        helpShare = "/bm share <id> | 1-12 | all — show a code to share. UI: /boo → BossMarkers",

        addInvalidMarker = "Invalid marker: 1..12 or r, b, g, p, y, o. Example: /bm add 1",
        addInvalidCoords = "Coordinates must be numbers: /bm add 1 X Y Z",
        characterNotInGame = "The character is not in game yet.",
        markerSet = "Marker %s set: X=%.1f Y=%.1f Z=%.1f",
        delInvalidMarker = "Invalid marker: 1..12 or r, b, g, p, y, o. Example: /bm del 1",
        markerDeleted = "Marker %s deleted",
        markerNotFound = "Marker %s not found",
        allMarkersCleared = "All markers in the current set were cleared.",
        activeElement = "Active element: %s",
        markerLine = "Marker %s: X=%.1f Y=%.1f Z=%.1f",
        shareSelectionHelp = "Marker selection: /bm share 1..12, /bm share 1-12, /bm share r|b|g|p|y|o or /bm share all",
        nothingToShare = "Nothing to share: the selected markers are not placed in the current zone.",
        markersZoneName = "Markers: %s",
        unknownCommand = "Unknown command. Type /bm help",

        receivedSavedLoaded = "Element \"%s\" saved and loaded.",
        receivedOverwrittenLoaded = "Element \"%s\" overwritten and loaded.",
        receivedDraftLoaded = "Markers (%d) loaded into draft: %s.",
        sharedSuffix = "shared",
        sharedFallbackName = "%s — получено",
        markersDefaultName = "Markers",

        zonePrefix = "Zone: ",
        noMarkers = "This element has no markers yet",
        placeholder = "Current zone draft. Select an element on the left or create a new one from current markers.",
        actionLoad = "Load",
        actionClear = "Clear",
        actionShare = "Share",
        actionSave = "Save",
        actionCancel = "Cancel",
        actionClose = "Close",
        actionCreate = "Create",
        actionDelete = "Delete",
        actionRename = "Rename",
        actionOverwrite = "Overwrite",
        actionSaveAs = "Save as",
        actionDeleteMarker = "Delete marker",
        elementsTitle = "Elements",
        elementsNameTitle = "Element name",
        markersTitle = "Markers",

        settingsTitle = "Settings",
        settingsReceivePrivate = "Receive marker codes from private messages",
        settingsReceiveParty = "Receive marker codes from party and raid chat",

        dialogTitle = "Shared markers",
        dialogBody = "Do you want to save the markers?",
        markersCountPrefix = "Markers: ",
        conflictTitle = "Element already exists",
        conflictBody = "An element named \"%s\" already exists. What should be done with the received markers?",
        saveAsLabel = "Enter a new element name:",
        saveAsError = "Could not save the element with this name.",
    },
}

local COLORS = {
    ru = {
        r = "красный",
        b = "синий",
        g = "зелёный",
        p = "фиолетовый",
        y = "жёлтый",
        o = "оранжевый",
    },
    en = {
        r = "red",
        b = "blue",
        g = "green",
        p = "purple",
        y = "yellow",
        o = "orange",
    },
}

local ERROR_KEYS = {
    EMPTY_NAME = "errorEmptyName",
    NAME_TOO_LONG = "errorNameTooLong",
    DUPLICATE_NAME = "errorDuplicateName",
    NO_MARKERS = "errorNoMarkers",
    NO_ZONE = "errorNoZone",
    NOT_LOADED = "errorNotLoaded",
    NOT_FOUND = "errorNotFound",
}

local current = "ru"

function Locale.SetLanguage(language)
    if language == "ru" or language == "en" then
        current = language
    end
end

function Locale.GetLanguage()
    return current
end

function Locale.Table(language)
    return STRINGS[language or current] or STRINGS.ru
end

function Locale.Get(key)
    return Locale.Table()[key]
end

function Locale.GetIn(language, key)
    local tbl = STRINGS[language] or STRINGS.ru
    return tbl[key]
end

function Locale.ErrorText(errorCode)
    return Locale.Get(ERROR_KEYS[errorCode] or "errorSaveFailed")
end

function Locale.ColorName(id)
    local colors = COLORS[current] or COLORS.ru
    return colors[id] or COLORS.ru[id]
end

function Locale.MarkerCommandLabel(id)
    local color = Locale.ColorName(id)
    if color then
        return tostring(id) .. " (" .. color .. ")"
    end
    return tostring(id)
end

function Locale.MarkerUiLabel(id)
    local color = Locale.ColorName(id)
    if color then
        return tostring(id) .. " — " .. color
    end
    return tostring(id)
end

Global("BMLocale", Locale)
