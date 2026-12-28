-- UIReference demo: shows reference modules inside the game.
-- Demo-only code: it is not part of any module and is not meant for copying.

local ADDON_NAME = "UIReference"
local DEMO_GROUP = "UIRefDemoWidgets"

local state = {
    window = nil,
    menu = nil,
    launcher = nil,
    panel = nil,
    title = nil,
    hint = nil,
    created = {},
    captions = {},
    textPanel = nil,
    textTitle = nil,
    textHint = nil,
    textButtons = {},
    checkPanel = nil,
    checkTitle = nil,
    checkHint = nil,
    checkboxes = {},
    checkCaptions = {},
    inputPanel = nil,
    inputTitle = nil,
    inputHint = nil,
    inputs = {},
    contextPanel = nil,
    contextTitle = nil,
    contextButton = nil,
    modalPanel = nil,
    modalTitle = nil,
    modalButtons = {},
    listPanel = nil,
    listTitle = nil,
    listHint = nil,
    list = nil,
    md = nil,
    acc = nil,
    accTexts = {},
    hud = nil,
    hudLine1 = nil,
    hudLine2 = nil,
    hudButton = nil,
    settings = nil,
    toastPanel = nil,
    toastTitle = nil,
    toastHint = nil,
    toastButtons = {},
    announcementPanel = nil,
    announcementTitle = nil,
    announcementHint = nil,
    announcementButtons = {},
    tracker = nil,
    trackerPanel = nil,
    trackerTitle = nil,
    trackerHint = nil,
    trackerButtons = {},
    trackerDone = false,
    trackerNoReminder = false,
    timers = nil,
    timerPaused = false,
    timerAddIndex = 0,
    timerIconIndex = 0,
    timerLabelKeys = {},
    timerPanel = nil,
    timerTitle = nil,
    timerHint = nil,
    timerButtons = {},
    sliders = {},
    sliderPanel = nil,
    sliderTitle = nil,
    sliderHint = nil,
    sliderButtons = {},
    sliderDisabled = true,
    progressBars = {},
    progressPanel = nil,
    progressTitle = nil,
    progressHint = nil,
    progressButtons = {},
    progressDisabled = true,
    radioGroup1 = nil,
    radioGroup2 = nil,
    radioTitle1 = nil,
    radioTitle2 = nil,
    radioStatus1 = nil,
    radioStatus2 = nil,
    radioPanel = nil,
    radioTitle = nil,
    radioHint = nil,
    radioButtons = {},
    radioDisabled = false,
    searchFields = {},
    searchPanel = nil,
    searchTitle = nil,
    searchHint = nil,
    searchButtons = {},
    searchArea = nil,
    searchCardTitle = nil,
    searchField1 = nil,
    searchField2 = nil,
    searchField3 = nil,
    searchStatus = nil,
    searchLastEventKey = nil,
    searchField2UserChanged = false,
    badges = {},
    badgePanel = nil,
    badgeTitle = nil,
    badgeHint = nil,
    badgeButtons = {},
    badgeArea = nil,
    badgeCardTitle = nil,
    badgeButtonRaid = nil,
    badgeButtonLoot = nil,
    badgeColorOffset = 0,
    badgeVisible = true,
    dropdown = nil,
    dropdownPanel = nil,
    dropdownTitle = nil,
    dropdownHint = nil,
    dropdownButton = nil,
    dropdownDisabled = false,
    tooltipPanel = nil,
    tooltipTitle = nil,
    tooltipHint = nil,
    tooltipLabelHelp = nil,
    tooltipLabelZone = nil,
    tooltipHelpShort = nil,
    tooltipHelpLong = nil,
    tooltipArea = nil,
    tooltipHotButton = nil,
    tabs = nil,
    tabId = nil,
    language = "ru",
    retryToken = nil,
}

local TEXTS = {
    ru = {
        windowTitle = "UIReference - эталонные модули",
        hint = "Наведение и нажатие показывают состояния; клик по кнопке переключает selected.",
        captions = { "обычная", "выбрана", "выкл.", "текст X", "текст ..." },
        quickSave = "Сохранить",
        quickShare = "Поделиться",
        textHint = "Клик по обычной или выбранной кнопке переключает selected; красная рамка текста — danger, серая — disabled.",
        textLabels = { "Обычная", "Выбрана", "Удалить", "Недоступна", "ОК", "Отмена" },
        checkHint = "Клик переключает; серый — disabled.",
        checkLabels = { "выкл.", "вкл.", "серый" },
        inputHint = "Пустое поле с подсказкой и заполненное; Enter/Esc — в лог.",
        inputPlaceholder = "Введите текст...",
        contextTitle = "ContextMenu",
        contextButton = "Открыть",
        contextItems = { "Открыть", "Переименовать", "Поделиться", "Удалить", "Недоступно", "Отмена" },
        accordion = {
            { title = "Уведомления", desc = "Показывать подсказки о механиках босса во время боя.", check = "Показывать уведомление" },
            { title = "Звук", desc = "Проигрывать звук при появлении новой механики." },
            { title = "Таймеры", desc = "Показывать полосы таймеров во время боя." },
        },
        modalTitle = "ModalDialog",
        modalButtons = { "Ввод", "Вопрос" },
        modalPromptTitle = "Введите имя",
        modalPromptMessage = "Имя сохраняемого набора:",
        modalPromptValue = "Мой набор",
        modalPromptPlaceholder = "Введите имя...",
        modalPromptError = "Имя не может быть пустым",
        modalConfirmTitle = "Удалить элемент?",
        modalConfirmMessage = "Действие нельзя отменить.",
        modalSave = "Сохранить",
        modalDelete = "Удалить",
        modalCancel = "Отмена",
        listTitle = "List / строки 32px",
        listHint = "Клик выбирает; колесо и скроллбар прокручивают.",
        listItems = { "Строка 1", "Строка 2", "Строка 3", "Строка 4", "Строка 5", "Строка 6", "Строка 7", "Строка 8" },
        mdTitle = "MasterDetail",
        mdEmpty = "Выберите элемент",
        mdAction = "Открыть",
        mdItems = {
            { label = "Набор 1", title = "Сохранённый набор 1", desc = "Первый набор меток для рейда." },
            { label = "Набор 2", title = "Сохранённый набор 2", desc = "Второй набор меток для рейда." },
            { label = "Набор 3", title = "Сохранённый набор 3", desc = "Третий набор меток для рейда." },
            { label = "Набор 4", title = "Сохранённый набор 4", desc = "Четвёртый набор меток для рейда." },
            { label = "Набор 5", title = "Сохранённый набор 5", desc = "Пятый набор меток для рейда." },
            { label = "Набор 6", title = "Сохранённый набор 6", desc = "Шестой набор меток для рейда." },
        },
        tabButtons = "Кнопки",
        tabFields = "Поля",
        tabRadio = "Радио",
        tabSearch = "Поиск",
        tabLists = "Списки",
        tabSettings = "Настройки",
        tabTimers = "Таймеры",
        tabSliders = "Слайдеры",
        tabProgress = "Прогресс",
        tabBadges = "Значки",
        tabTooltips = "Подсказки",
        hudTitle = "Сводка фарма",
        hudLine1 = "Золото: 12 345",
        hudLine2 = "Убито: 128",
        hudButton = "Сбросить",
        settingsSave = "Сохранить",
        settingsReset = "Сбросить",
        settingsSaved = "Сохранено",
        settingsDirty = "Есть несохранённые изменения",
        settingsSections = {
            { title = "Уведомления" },
            { title = "Отображение" },
        },
        settingsRows = {
            hints = { label = "Показывать подсказки", desc = "Подсказки о механиках босса во время боя." },
            sound = { label = "Звук", desc = "Проигрывать звук при появлении новой механики." },
            groupSync = { label = "Синхронизация с группой", desc = "Недоступно вне группы." },
            compact = { label = "Компактный режим", desc = "Скрывать описания и оставлять только заголовки." },
            profile = { label = "Название профиля", desc = "Используется в списке сохранённых наборов.", placeholder = "Мой профиль" },
            delay = { label = "Задержка, сек", desc = "Пауза перед показом маркера.", placeholder = "0" },
        },
        toastTitle = "Toast / уведомления",
        toastHint = "Кнопки показывают уведомление в правом верхнем углу; таймер и кнопка X закрывают его.",
        toastButtons = { "Инфо", "Успех", "Внимание", "Ошибка", "Без таймера" },
        toastInfoTitle = "Подсказка",
        toastInfoMessage = "Маркер установлен: левая метка.",
        toastSuccessTitle = "Сохранено",
        toastSuccessMessage = "Набор меток \"Рейд\" сохранён.",
        toastWarningTitle = "Внимание",
        toastWarningMessage = "До начала боя осталось 10 секунд.",
        toastErrorTitle = "Ошибка",
        toastErrorMessage = "Не удалось загрузить набор меток.",
        toastStickyTitle = "Без таймера",
        toastStickyMessage = "Закройте уведомление кнопкой X.",
        announcementTitle = "AnnouncementOverlay / объявления",
        announcementHint = "Объявление появляется вверху по центру; несколько вызовов выстраиваются в очередь.",
        announcementButtons = { "Инфо", "Успех", "Внимание", "Опасность", "Очередь" },
        announcementInfoTitle = "Сбор рейда",
        announcementInfoMessage = "Сбор через 30 секунд.",
        announcementSuccessTitle = "Босс побеждён",
        announcementSuccessMessage = "Награда получена.",
        announcementWarningTitle = "Внимание",
        announcementWarningMessage = "Скоро появится механика: волна.",
        announcementDangerTitle = "Опасность",
        announcementDangerMessage = "Лужа под ногами — отойдите!",
        announcementQueue = {
            { title = "Очередь 1/3", message = "Первое объявление." },
            { title = "Очередь 2/3", message = "Второе объявление." },
            { title = "Очередь 3/3", message = "Третье объявление." },
        },
        trackerPanelTitle = "TrackerHud / трекер",
        trackerPanelHint = "Кнопка T слева внизу открывает панель; рядом — напоминание.",
        trackerButtons = { "Открыть", "Выполнено", "Сбросить", "Без текста" },
        trackerTitle = "Иркалла",
        trackerBalance = "12 345",
        trackerEvent = "Событие: Пылающая бездна",
        trackerDailyLabel = "Ежедневные задания",
        trackerDailyTodo = "Не выполнено",
        trackerDailyDone = "Выполнено",
        trackerWeeklyLabel = "Недельные задания",
        trackerWeeklyTodo = "3 / 7",
        trackerWeeklyDone = "7 / 7",
        trackerNextRun = "Сброс через 2 ч 15 мин",
        trackerReminderSoon = "Событие через 15 мин",
        trackerReminderActive = "Событие уже идёт",
        timerPanelTitle = "TimerBars / таймеры",
        timerPanelHint = "Иконки умений берутся из книжки заклинаний; последние 5 секунд время краснеет.",
        timerButtons = { "8 сек", "15 сек", "60 сек", "Пауза", "Очистить" },
        timerButtonPause = "Пауза",
        timerButtonResume = "Продолжить",
        timerFlash = "Вспышка",
        timerWave = "Волна",
        timerPuddle = "Лужа под ногами",
        timerReset = "Сброс события",
        timerAddFlash = "Вспышка",
        timerAddWave = "Волна",
        timerAddReset = "Сброс",
        sliderPanelTitle = "Slider / слайдеры",
        sliderPanelHint = "Клик и перетаскивание меняют значение; шаг, суффикс, decimals и disabled.",
        sliderButtonToggle = "Переключить disabled",
        sliderVolume = "Громкость",
        sliderDelay = "Задержка",
        sliderQuality = "Качество",
        sliderOpacity = "Прозрачность",
        sliderSecondsSuffix = " с",
        progressPanelTitle = "ProgressBar / прогресс",
        progressPanelHint = "Шкала обновляется плавно; кнопки меняют значения, сбрасывают их и переключают disabled.",
        progressButtons = { "Обновить", "Сброс", "Переключить disabled" },
        progressLabels = { "Загрузка", "Синхронизация", "Заполнение", "Здоровье" },
        radioPanelTitle = "RadioGroup / выбор",
        radioPanelHint = "Клик по строке выбирает один вариант; disabled-строка не выбирается, выбранный вариант подсвечивается.",
        radioButtons = { "Случайный выбор", "Переключить disabled" },
        radioGroup1Title = "Режим уведомлений",
        radioGroup1Items = {
            { id = "auto", label = "Автоматически" },
            { id = "high", label = "Высокое" },
            { id = "medium", label = "Среднее" },
            { id = "low", label = "Низкое" },
            { id = "off", label = "Отключено", disabled = true },
        },
        radioGroup2Title = "Когда показывать",
        radioGroup2Items = {
            { id = "always", label = "Всегда" },
            { id = "combat", label = "В бою" },
            { id = "raid", label = "В рейде" },
            { id = "never", label = "Никогда" },
        },
        radioSelectedPrefix = "Выбрано: ",
        searchPanelTitle = "SearchField / поиск",
        searchPanelHint = "Поле поиска: лупа, плейсхолдер и кнопка X при непустом тексте; Enter и Esc пишут в лог.",
        searchButtons = { "Вставить пример", "Очистить" },
        searchCardTitle = "Поля поиска",
        searchPlaceholder1 = "Поиск по названию...",
        searchPlaceholder2 = "Поиск по рейду...",
        searchPlaceholder3 = "Поиск отключён",
        searchSampleText = "Рейд",
        searchStatusIdle = "Статус: ожидание",
        searchStatusPrefix = "Событие: ",
        searchEvents = {
            change = "изменение",
            submit = "Enter",
            clear = "очистка",
            escape = "Esc",
            focus = "фокус",
            blur = "потеря фокуса",
        },
        badgePanelTitle = "Badge / цветовые индикаторы",
        badgePanelHint = "Цветовые точки статусов привязаны к кнопкам; клик по точке проходит к кнопке под ней.",
        badgeButtons = { "Сменить цвета", "Сброс", "Скрыть/показать" },
        badgeCardTitle = "Цветовые индикаторы на кнопках",
        badgeTargetRaid = "Рейд",
        badgeTargetLoot = "Добыча",
        dropdownPanelTitle = "Dropdown / выбор",
        dropdownPanelHint = "Клик открывает список; выбор обновляет значение и пишет в лог.",
        dropdownButtonToggle = "Переключить disabled",
        dropdownPlaceholder = "Выберите значение",
        dropdownItems = {
            { id = "auto", label = "Автоматически" },
            { id = "high", label = "Высокое" },
            { id = "medium", label = "Среднее" },
            { id = "low", label = "Низкое" },
            { id = "off", label = "Отключено", disabled = true },
        },
        tooltipPanelTitle = "Tooltip / подсказки",
        tooltipPanelHint = "Наведите на значок ? или на зону: подсказка появляется с задержкой 350 мс и скрывается при уходе.",
        tooltipLabelHelp = "Наведите на значок ?:",
        tooltipShortTitle = "Подсказка",
        tooltipShortMessage = "Короткая подсказка над иконкой.",
        tooltipLongTitle = "Длинный текст",
        tooltipLongMessage = "Многострочный текст переносится по ширине 280 px; подсказка открывается над якорем и переворачивается вниз, если сверху не хватает места.",
        tooltipLabelZone = "Зона наведения:",
        tooltipZoneButton = "Наведите сюда",
        tooltipZoneTitle = "Зона",
        tooltipZoneMessage = "Прозрачная кнопка-зона 300×40; подсказка привязана к её прямоугольнику.",
    },
    en = {
        windowTitle = "UIReference - reference modules",
        hint = "Hover and press show states; click a normal or text button to toggle selected.",
        captions = { "normal", "selected", "disabled", "text X", "text ..." },
        quickSave = "Save",
        quickShare = "Share",
        textHint = "Click a normal or selected button to toggle selected; red label is danger, grey label is disabled.",
        textLabels = { "Normal", "Selected", "Delete", "Disabled", "OK", "Cancel" },
        checkHint = "Click toggles; grey is disabled.",
        checkLabels = { "off", "on", "disabled" },
        inputHint = "Placeholder and filled field; Enter/Esc write to log.",
        inputPlaceholder = "Type text...",
        contextTitle = "ContextMenu",
        contextButton = "Open",
        contextItems = { "Open", "Rename", "Share", "Delete", "Disabled", "Cancel" },
        accordion = {
            { title = "Notifications", desc = "Show boss mechanic hints during the fight.", check = "Show notification" },
            { title = "Sound", desc = "Play a sound when a new mechanic appears." },
            { title = "Timers", desc = "Show timer bars during the fight." },
        },
        modalTitle = "ModalDialog",
        modalButtons = { "Prompt", "Confirm" },
        modalPromptTitle = "Enter name",
        modalPromptMessage = "Saved set name:",
        modalPromptValue = "My set",
        modalPromptPlaceholder = "Type name...",
        modalPromptError = "Name cannot be empty",
        modalConfirmTitle = "Delete item?",
        modalConfirmMessage = "This action cannot be undone.",
        modalSave = "Save",
        modalDelete = "Delete",
        modalCancel = "Cancel",
        listTitle = "List / 32px rows",
        listHint = "Click selects; wheel and scrollbar scroll.",
        listItems = { "Row 1", "Row 2", "Row 3", "Row 4", "Row 5", "Row 6", "Row 7", "Row 8" },
        mdTitle = "MasterDetail",
        mdEmpty = "Select an item",
        mdAction = "Open",
        mdItems = {
            { label = "Set 1", title = "Saved set 1", desc = "First marker set for the raid." },
            { label = "Set 2", title = "Saved set 2", desc = "Second marker set for the raid." },
            { label = "Set 3", title = "Saved set 3", desc = "Third marker set for the raid." },
            { label = "Set 4", title = "Saved set 4", desc = "Fourth marker set for the raid." },
            { label = "Set 5", title = "Saved set 5", desc = "Fifth marker set for the raid." },
            { label = "Set 6", title = "Saved set 6", desc = "Sixth marker set for the raid." },
        },
        tabButtons = "Buttons",
        tabFields = "Fields",
        tabRadio = "Radio",
        tabSearch = "Search",
        tabLists = "Lists",
        tabSettings = "Settings",
        tabTimers = "Timers",
        tabSliders = "Sliders",
        tabProgress = "Progress",
        tabBadges = "Badges",
        tabTooltips = "Tooltips",
        hudTitle = "Farm summary",
        hudLine1 = "Gold: 12,345",
        hudLine2 = "Kills: 128",
        hudButton = "Reset",
        settingsSave = "Save",
        settingsReset = "Reset",
        settingsSaved = "Saved",
        settingsDirty = "Unsaved changes",
        settingsSections = {
            { title = "Notifications" },
            { title = "Display" },
        },
        settingsRows = {
            hints = { label = "Show hints", desc = "Show boss mechanic hints during the fight." },
            sound = { label = "Sound", desc = "Play a sound when a new mechanic appears." },
            groupSync = { label = "Group sync", desc = "Unavailable outside a group." },
            compact = { label = "Compact mode", desc = "Hide descriptions and keep only titles." },
            profile = { label = "Profile name", desc = "Used in the saved sets list.", placeholder = "My profile" },
            delay = { label = "Delay, sec", desc = "Pause before showing the marker.", placeholder = "0" },
        },
        toastTitle = "Toast / notifications",
        toastHint = "Buttons show a toast in the top-right corner; the timer and X close it.",
        toastButtons = { "Info", "Success", "Warning", "Error", "Sticky" },
        toastInfoTitle = "Hint",
        toastInfoMessage = "Marker placed: left marker.",
        toastSuccessTitle = "Saved",
        toastSuccessMessage = "Marker set \"Raid\" saved.",
        toastWarningTitle = "Warning",
        toastWarningMessage = "10 seconds until the pull.",
        toastErrorTitle = "Error",
        toastErrorMessage = "Failed to load the marker set.",
        toastStickyTitle = "Sticky",
        toastStickyMessage = "Close this notification with X.",
        announcementTitle = "AnnouncementOverlay / announcements",
        announcementHint = "The announcement appears at the top center; several calls are queued.",
        announcementButtons = { "Info", "Success", "Warning", "Danger", "Queue" },
        announcementInfoTitle = "Raid ready check",
        announcementInfoMessage = "Pull in 30 seconds.",
        announcementSuccessTitle = "Boss defeated",
        announcementSuccessMessage = "Reward received.",
        announcementWarningTitle = "Warning",
        announcementWarningMessage = "Incoming mechanic: wave.",
        announcementDangerTitle = "Danger",
        announcementDangerMessage = "Puddle under your feet — move out!",
        announcementQueue = {
            { title = "Queue 1/3", message = "First announcement." },
            { title = "Queue 2/3", message = "Second announcement." },
            { title = "Queue 3/3", message = "Third announcement." },
        },
        trackerPanelTitle = "TrackerHud / tracker",
        trackerPanelHint = "Bottom-left T opens the panel; reminder text appears next to it.",
        trackerButtons = { "Toggle", "Complete", "Reset", "No text" },
        trackerTitle = "Irkalla",
        trackerBalance = "12,345",
        trackerEvent = "Event: Burning Abyss",
        trackerDailyLabel = "Daily quests",
        trackerDailyTodo = "Not completed",
        trackerDailyDone = "Completed",
        trackerWeeklyLabel = "Weekly quests",
        trackerWeeklyTodo = "3 / 7",
        trackerWeeklyDone = "7 / 7",
        trackerNextRun = "Reset in 2h 15m",
        trackerReminderSoon = "Event in 15 min",
        trackerReminderActive = "Event is active",
        timerPanelTitle = "TimerBars / timers",
        timerPanelHint = "Cast icons come from the spellbook; the last 5 seconds turn the time red.",
        timerButtons = { "8 sec", "15 sec", "60 sec", "Pause", "Clear" },
        timerButtonPause = "Pause",
        timerButtonResume = "Resume",
        timerFlash = "Flash",
        timerWave = "Wave",
        timerPuddle = "Puddle under feet",
        timerReset = "Event reset",
        timerAddFlash = "Flash",
        timerAddWave = "Wave",
        timerAddReset = "Reset",
        sliderPanelTitle = "Slider / sliders",
        sliderPanelHint = "Click and drag change the value; step, suffix, decimals and disabled state.",
        sliderButtonToggle = "Toggle disabled",
        sliderVolume = "Volume",
        sliderDelay = "Delay",
        sliderQuality = "Quality",
        sliderOpacity = "Opacity",
        sliderSecondsSuffix = " s",
        progressPanelTitle = "ProgressBar / progress",
        progressPanelHint = "The bar updates smoothly; buttons randomize values, reset them and toggle disabled.",
        progressButtons = { "Randomize", "Reset", "Toggle disabled" },
        progressLabels = { "Loading", "Sync", "Filling", "Health" },
        radioPanelTitle = "RadioGroup / choice",
        radioPanelHint = "Click a row to select one option; a disabled row cannot be selected, the current choice is highlighted.",
        radioButtons = { "Random choice", "Toggle disabled" },
        radioGroup1Title = "Notification mode",
        radioGroup1Items = {
            { id = "auto", label = "Auto" },
            { id = "high", label = "High" },
            { id = "medium", label = "Medium" },
            { id = "low", label = "Low" },
            { id = "off", label = "Disabled", disabled = true },
        },
        radioGroup2Title = "When to show",
        radioGroup2Items = {
            { id = "always", label = "Always" },
            { id = "combat", label = "In combat" },
            { id = "raid", label = "In raid" },
            { id = "never", label = "Never" },
        },
        radioSelectedPrefix = "Selected: ",
        searchPanelTitle = "SearchField / search",
        searchPanelHint = "Search field: magnifier, placeholder and X button when text is not empty; Enter and Esc write to the log.",
        searchButtons = { "Fill sample", "Clear" },
        searchCardTitle = "Search fields",
        searchPlaceholder1 = "Search by name...",
        searchPlaceholder2 = "Search raid...",
        searchPlaceholder3 = "Search is disabled",
        searchSampleText = "Raid",
        searchStatusIdle = "Status: idle",
        searchStatusPrefix = "Event: ",
        searchEvents = {
            change = "change",
            submit = "Enter",
            clear = "clear",
            escape = "Esc",
            focus = "focus",
            blur = "blur",
        },
        badgePanelTitle = "Badge / color indicators",
        badgePanelHint = "Status color dots are anchored to buttons; a click passes through the dot to the button below.",
        badgeButtons = { "Cycle colors", "Reset", "Toggle visible" },
        badgeCardTitle = "Color indicators on controls",
        badgeTargetRaid = "Raid",
        badgeTargetLoot = "Loot",
        dropdownPanelTitle = "Dropdown / select",
        dropdownPanelHint = "Click opens the list; selection updates the value and writes to the log.",
        dropdownButtonToggle = "Toggle disabled",
        dropdownPlaceholder = "Select a value",
        dropdownItems = {
            { id = "auto", label = "Auto" },
            { id = "high", label = "High" },
            { id = "medium", label = "Medium" },
            { id = "low", label = "Low" },
            { id = "off", label = "Disabled", disabled = true },
        },
        tooltipPanelTitle = "Tooltip / hints",
        tooltipPanelHint = "Hover over \"?\" or the zone: the tooltip appears after 350 ms and hides on leave.",
        tooltipLabelHelp = "Hover over \"?\":",
        tooltipShortTitle = "Hint",
        tooltipShortMessage = "Short tooltip above the icon.",
        tooltipLongTitle = "Long text",
        tooltipLongMessage = "Multiline text wraps to the 280 px width; the tooltip opens above the anchor and flips below when there is no room on top.",
        tooltipLabelZone = "Hover zone:",
        tooltipZoneButton = "Hover here",
        tooltipZoneTitle = "Zone",
        tooltipZoneMessage = "A transparent 300x40 button zone; the tooltip is anchored to its rectangle.",
    },
}

local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return nil
end

local function IsValid(widget)
    if not widget then return false end
    return Try(function() return widget:IsValid() end) == true
end

local function Log(message)
    pcall(common.LogInfo, ADDON_NAME, tostring(message))
end

-- Compact UTF-8 (Cyrillic + ASCII) to cp1251 before userMods.ToWString.
-- Real addons usually already have a full Wide() helper (see BossMarkersV1).
local function Wide(value)
    local source = tostring(value or "")
    local out = {}
    local index = 1
    while index <= #source do
        local byte = source:byte(index)
        if byte < 0x80 then
            out[#out + 1] = string.char(byte)
            index = index + 1
        elseif (byte == 0xD0 or byte == 0xD1) and source:byte(index + 1) then
            local second = source:byte(index + 1)
            local cp = (byte == 0xD0 and 0x400 or 0x440) + (second - 0x80)
            local native = 0x3F
            if cp == 0x401 then
                native = 0xA8
            elseif cp == 0x451 then
                native = 0xB8
            elseif cp >= 0x410 and cp <= 0x44F then
                native = cp - 0x410 + 0xC0
            end
            out[#out + 1] = string.char(native)
            index = index + 2
        else
            out[#out + 1] = "?"
            index = index + 1
        end
    end
    local ok, result = pcall(userMods.ToWString, table.concat(out))
    if ok and result ~= nil then return result end
    return source
end

local function SetLabelText(widget, plainText)
    if not IsValid(widget) then return end
    pcall(function() widget:SetVal("value", Wide(plainText)) end)
end

local function SetPlacement(widget, x, y, w, h)
    if not IsValid(widget) then return end
    pcall(function()
        widget:SetPlacementPlain({
            alignX = WIDGET_ALIGN_LOW,
            alignY = WIDGET_ALIGN_LOW,
            posX = x or 0,
            posY = y or 0,
            sizeX = w or 32,
            sizeY = h or 32,
        })
    end)
end

local function GetForm()
    local form = rawget(_G, "mainForm")
    if form then return form end
    return Try(common.GetAddonMainForm, ADDON_NAME)
end

local function GetScreenSize()
    local params = Try(common.GetPosConverterParams)
    if type(params) == "table" then
        local w = tonumber(params.fullVirtualSizeX) or 0
        local h = tonumber(params.fullVirtualSizeY) or 0
        if w > 0 and h > 0 then return w, h end
    end
    return 1600, 900
end


local function CreateFromGroup(groupName, templateName, parent, name, x, y, w, h)
    local form = GetForm()
    if not form then return nil end
    local group = Try(common.GetAddonRelatedWidgetGroup, groupName, true)
    if not group then return nil end
    local desc = Try(function() return group:GetWidget(templateName) end)
    if not desc then return nil end
    local widget = Try(function() return form:CreateChildByDesc(desc) end)
    if not widget then return nil end
    if parent then
        pcall(function() parent:AddChild(widget) end)
    end
    if name then
        pcall(function() widget:SetName(name) end)
    end
    SetPlacement(widget, x, y, w, h)
    pcall(function() widget:Show(true) end)
    return widget
end

local function Remember(widget)
    if widget then state.created[#state.created + 1] = widget end
    return widget
end

local function ClearDynamic()
    if UITooltip then
        pcall(UITooltip.Hide)
        if state.tooltipHelpShort then pcall(UITooltip.Destroy, state.tooltipHelpShort) end
        if state.tooltipHelpLong then pcall(UITooltip.Destroy, state.tooltipHelpLong) end
        if state.tooltipArea then pcall(UITooltip.Destroy, state.tooltipArea) end
    end
    if state.dropdown then
        pcall(UIDropdown.Destroy, state.dropdown)
        state.dropdown = nil
    end
    if state.sliders then
        for _, slider in ipairs(state.sliders) do
            pcall(UISlider.Destroy, slider)
        end
        state.sliders = {}
    end
    if UIProgressBar and state.progressBars then
        for _, bar in ipairs(state.progressBars) do
            pcall(UIProgressBar.Destroy, bar)
        end
        state.progressBars = {}
    end
    if UIRadioGroup then
        if state.radioGroup1 then pcall(UIRadioGroup.Destroy, state.radioGroup1) end
        if state.radioGroup2 then pcall(UIRadioGroup.Destroy, state.radioGroup2) end
    end
    if UISearchField then
        for _, field in ipairs(state.searchFields or {}) do
            pcall(UISearchField.Destroy, field)
        end
        state.searchFields = {}
    end
    if UIBadge and state.badges then
        for _, badge in ipairs(state.badges) do
            pcall(UIBadge.Destroy, badge)
        end
        state.badges = {}
    end
    if state.timers then
        pcall(UITimerBars.Destroy, state.timers)
        state.timers = nil
    end
    if state.tracker then
        pcall(UITrackerHud.Destroy, state.tracker)
        state.tracker = nil
    end
    if UIAnnouncement then
        pcall(UIAnnouncement.Clear, true)
    end
    if UIToast then
        pcall(UIToast.Clear, true)
    end
    if state.settings then
        pcall(UISettingsForm.Destroy, state.settings)
        state.settings = nil
    end
    if state.hud then
        pcall(UIHud.Destroy, state.hud)
        state.hud = nil
    end
    if state.menu then
        pcall(UIQuickMenu.Destroy, state.menu)
        state.menu = nil
    end
    if state.window then
        pcall(UIWindow.Destroy, state.window)
        state.window = nil
    end
    for _, widget in ipairs(state.created) do
        if IsValid(widget) then
            pcall(function() widget:DestroyWidget() end)
        end
    end
    state.created = {}
    state.captions = {}
    state.textPanel = nil
    state.textTitle = nil
    state.textHint = nil
    state.textButtons = {}
    state.checkPanel = nil
    state.checkTitle = nil
    state.checkHint = nil
    state.checkboxes = {}
    state.checkCaptions = {}
    state.inputPanel = nil
    state.inputTitle = nil
    state.inputHint = nil
    state.inputs = {}
    state.contextPanel = nil
    state.contextTitle = nil
    state.contextButton = nil
    state.modalPanel = nil
    state.modalTitle = nil
    state.modalButtons = {}
    state.listPanel = nil
    state.listTitle = nil
    state.listHint = nil
    state.list = nil
    state.md = nil
    state.acc = nil
    state.accTexts = {}
    state.hudLine1 = nil
    state.hudLine2 = nil
    state.hudButton = nil
    state.settings = nil
    state.toastPanel = nil
    state.toastTitle = nil
    state.toastHint = nil
    state.toastButtons = {}
    state.announcementPanel = nil
    state.announcementTitle = nil
    state.announcementHint = nil
    state.announcementButtons = {}
    state.trackerPanel = nil
    state.trackerTitle = nil
    state.trackerHint = nil
    state.trackerButtons = {}
    state.trackerDone = false
    state.trackerNoReminder = false
    state.timerPaused = false
    state.timerAddIndex = 0
    state.timerIconIndex = 0
    state.timerLabelKeys = {}
    state.timerPanel = nil
    state.timerTitle = nil
    state.timerHint = nil
    state.timerButtons = {}
    state.sliders = {}
    state.sliderPanel = nil
    state.sliderTitle = nil
    state.sliderHint = nil
    state.sliderButtons = {}
    state.sliderDisabled = true
    state.progressBars = {}
    state.progressPanel = nil
    state.progressTitle = nil
    state.progressHint = nil
    state.progressButtons = {}
    state.progressDisabled = true
    state.radioGroup1 = nil
    state.radioGroup2 = nil
    state.radioTitle1 = nil
    state.radioTitle2 = nil
    state.radioStatus1 = nil
    state.radioStatus2 = nil
    state.radioPanel = nil
    state.radioTitle = nil
    state.radioHint = nil
    state.radioButtons = {}
    state.radioDisabled = false
    state.searchFields = {}
    state.searchPanel = nil
    state.searchTitle = nil
    state.searchHint = nil
    state.searchButtons = {}
    state.searchArea = nil
    state.searchCardTitle = nil
    state.searchField1 = nil
    state.searchField2 = nil
    state.searchField3 = nil
    state.searchStatus = nil
    state.searchLastEventKey = nil
    state.searchField2UserChanged = false
    state.badges = {}
    state.badgePanel = nil
    state.badgeTitle = nil
    state.badgeHint = nil
    state.badgeButtons = {}
    state.badgeArea = nil
    state.badgeCardTitle = nil
    state.badgeButtonRaid = nil
    state.badgeButtonLoot = nil
    state.badgeColorOffset = 0
    state.badgeVisible = true
    state.dropdown = nil
    state.dropdownPanel = nil
    state.dropdownTitle = nil
    state.dropdownHint = nil
    state.dropdownButton = nil
    state.dropdownDisabled = false
    state.tooltipPanel = nil
    state.tooltipTitle = nil
    state.tooltipHint = nil
    state.tooltipLabelHelp = nil
    state.tooltipLabelZone = nil
    state.tooltipHelpShort = nil
    state.tooltipHelpLong = nil
    state.tooltipArea = nil
    state.tooltipHotButton = nil
    state.tabs = nil
    state.launcher = nil
    state.panel = nil
    state.title = nil
    state.hint = nil
end

local DEFS = {
    { variant = 0 },
    { variant = 1 },
    { variant = 0, disabled = true },
    { variant = 0, text = "X" },
    { variant = 1, text = "..." },
}

local function UpdateLauncherState()
    if IsValid(state.launcher) and state.window then
        IconButton32.SetSelected(state.launcher, UIWindow.IsVisible(state.window))
    end
end

local function BuildListItems()
    local labels = (TEXTS[state.language] or TEXTS.ru).listItems
    local items = {}
    for index = 1, 8 do
        items[index] = { id = "r" .. tostring(index), label = Wide(labels[index] or ("Item " .. tostring(index))) }
    end
    return items
end

local function BuildMasterItems()
    local defs = (TEXTS[state.language] or TEXTS.ru).mdItems
    local items = {}
    for index = 1, #defs do
        local def = defs[index]
        items[index] = {
            id = "md" .. tostring(index),
            label = Wide(def.label),
            title = Wide(def.title),
            description = Wide(def.desc),
        }
    end
    return items
end

local function BuildDropdownItems()
    local texts = TEXTS[state.language] or TEXTS.ru
    local out = {}
    for index, def in ipairs(texts.dropdownItems or {}) do
        out[index] = {
            id = def.id,
            label = Wide(def.label),
            disabled = def.disabled == true,
        }
    end
    return out
end

local function BuildRadioItems(textKey)
    local texts = TEXTS[state.language] or TEXTS.ru
    local out = {}
    for index, def in ipairs(texts[textKey] or {}) do
        out[index] = {
            id = def.id,
            label = Wide(def.label),
            disabled = def.disabled == true,
        }
    end
    return out
end

local function FindRadioLabel(texts, textKey, id)
    if not id then return "" end
    for _, def in ipairs(texts[textKey] or {}) do
        if def.id == id then return def.label end
    end
    return tostring(id)
end

local function RefreshRadioStatus()
    local texts = TEXTS[state.language] or TEXTS.ru
    if state.radioStatus1 then
        local id = state.radioGroup1 and UIRadioGroup.GetSelected(state.radioGroup1) or nil
        SetLabelText(state.radioStatus1, texts.radioSelectedPrefix .. FindRadioLabel(texts, "radioGroup1Items", id))
    end
    if state.radioStatus2 then
        local id = state.radioGroup2 and UIRadioGroup.GetSelected(state.radioGroup2) or nil
        SetLabelText(state.radioStatus2, texts.radioSelectedPrefix .. FindRadioLabel(texts, "radioGroup2Items", id))
    end
end

local function RefreshSearchStatus()
    if not state.searchStatus then return end
    local texts = TEXTS[state.language] or TEXTS.ru
    if state.searchLastEventKey then
        local events = texts.searchEvents or {}
        local label = events[state.searchLastEventKey] or tostring(state.searchLastEventKey)
        SetLabelText(state.searchStatus, texts.searchStatusPrefix .. label)
    else
        SetLabelText(state.searchStatus, texts.searchStatusIdle)
    end
end

local function BuildTrackerData(done)
    local texts = TEXTS[state.language] or TEXTS.ru
    return {
        title = Wide(texts.trackerTitle),
        balance = Wide(texts.trackerBalance),
        event = Wide(texts.trackerEvent),
        dailyLabel = Wide(texts.trackerDailyLabel),
        dailyText = Wide(done and texts.trackerDailyDone or texts.trackerDailyTodo),
        dailyState = done and "done" or "todo",
        dailyStrike = done,
        weeklyLabel = Wide(texts.trackerWeeklyLabel),
        weeklyText = Wide(done and texts.trackerWeeklyDone or texts.trackerWeeklyTodo),
        weeklyProgress = done and 1 or (3 / 7),
        weeklyState = done and "done" or "warn",
        nextRun = Wide(texts.trackerNextRun),
        reminder = state.trackerNoReminder and Wide("")
            or Wide(done and texts.trackerReminderActive or texts.trackerReminderSoon),
        reminderState = done and "active" or "soon",
    }
end

local function UpdateTexts()
    local texts = TEXTS[state.language] or TEXTS.ru
    if state.window then
        UIWindow.SetTitle(state.window, Wide(texts.windowTitle))
        UIWindow.SetLanguageLabel(state.window, state.language == "ru" and "RU" or "EN")
    end
    SetLabelText(state.title, "IconButton32 / 32x32")
    if state.tabs then
        UITabs.SetTabLabel(state.tabs, "buttons", Wide(texts.tabButtons))
        UITabs.SetTabLabel(state.tabs, "fields", Wide(texts.tabFields))
        UITabs.SetTabLabel(state.tabs, "radio", Wide(texts.tabRadio))
        UITabs.SetTabLabel(state.tabs, "search", Wide(texts.tabSearch))
        UITabs.SetTabLabel(state.tabs, "lists", Wide(texts.tabLists))
        UITabs.SetTabLabel(state.tabs, "settings", Wide(texts.tabSettings))
        UITabs.SetTabLabel(state.tabs, "timers", Wide(texts.tabTimers))
        UITabs.SetTabLabel(state.tabs, "sliders", Wide(texts.tabSliders))
        UITabs.SetTabLabel(state.tabs, "progress", Wide(texts.tabProgress))
        UITabs.SetTabLabel(state.tabs, "badges", Wide(texts.tabBadges))
        UITabs.SetTabLabel(state.tabs, "tooltips", Wide(texts.tabTooltips))
    end
    SetLabelText(state.hint, texts.hint)
    for index, caption in ipairs(state.captions) do
        SetLabelText(caption, texts.captions[index])
    end
    SetLabelText(state.textTitle, "TextButton / 32px")
    SetLabelText(state.textHint, texts.textHint)
    for index, button in ipairs(state.textButtons) do
        local label = texts.textLabels[index]
        if label then UITextButton.SetLabel(button, Wide(label)) end
    end
    SetLabelText(state.checkTitle, "Checkbox / 16x16")
    SetLabelText(state.checkHint, texts.checkHint)
    for index, caption in ipairs(state.checkCaptions) do
        SetLabelText(caption, texts.checkLabels[index])
    end
    SetLabelText(state.inputTitle, "Input / 32px")
    SetLabelText(state.inputHint, texts.inputHint)
    if state.inputs[1] then
        UIInput.SetPlaceholder(state.inputs[1], Wide(texts.inputPlaceholder))
    end
    SetLabelText(state.contextTitle, texts.contextTitle)
    if state.contextButton then
        UITextButton.SetLabel(state.contextButton, Wide(texts.contextButton))
    end
    SetLabelText(state.modalTitle, texts.modalTitle)
    for index, button in ipairs(state.modalButtons) do
        local label = texts.modalButtons[index]
        if label then UITextButton.SetLabel(button, Wide(label)) end
    end
    SetLabelText(state.listTitle, texts.listTitle)
    SetLabelText(state.listHint, texts.listHint)
    if state.list then
        UIList.SetItems(state.list, BuildListItems())
    end
    if state.md then
        UIMasterDetail.SetItems(state.md, BuildMasterItems())
        UIMasterDetail.SetActionLabel(state.md, 1, Wide(texts.mdAction))
    end
    if state.acc then
        local accIds = { "ua", "ub", "uc" }
        for index, id in ipairs(accIds) do
            local def = texts.accordion[index]
            local widgets = state.accTexts[index]
            if def then
                UIAccordion.SetTitle(state.acc, id, Wide(def.title))
                if widgets then
                    SetLabelText(widgets.desc, def.desc)
                    if widgets.label then SetLabelText(widgets.label, def.check) end
                end
            end
        end
    end
    if state.hud then
        UIHud.SetTitle(state.hud, Wide(texts.hudTitle))
        SetLabelText(state.hudLine1, texts.hudLine1)
        SetLabelText(state.hudLine2, texts.hudLine2)
        if state.hudButton then
            UITextButton.SetLabel(state.hudButton, Wide(texts.hudButton))
        end
    end
    if state.settings then
        UISettingsForm.SetSectionTitle(state.settings, "notifications", Wide(texts.settingsSections[1].title))
        UISettingsForm.SetSectionTitle(state.settings, "display", Wide(texts.settingsSections[2].title))
        for _, id in ipairs({ "hints", "sound", "groupSync", "compact", "profile", "delay" }) do
            local def = texts.settingsRows[id]
            if def then
                UISettingsForm.SetLabel(state.settings, id, Wide(def.label), Wide(def.desc))
                if def.placeholder then
                    UISettingsForm.SetPlaceholder(state.settings, id, Wide(def.placeholder))
                end
            end
        end
        UISettingsForm.SetButtonLabels(state.settings, Wide(texts.settingsSave), Wide(texts.settingsReset))
        UISettingsForm.SetStatusTexts(state.settings, Wide(texts.settingsSaved), Wide(texts.settingsDirty))
        UISettingsForm.Refresh(state.settings)
    end
    SetLabelText(state.toastTitle, texts.toastTitle)
    SetLabelText(state.toastHint, texts.toastHint)
    for index, button in ipairs(state.toastButtons) do
        local label = texts.toastButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    SetLabelText(state.announcementTitle, texts.announcementTitle)
    SetLabelText(state.announcementHint, texts.announcementHint)
    for index, button in ipairs(state.announcementButtons) do
        local label = texts.announcementButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    if state.tracker then
        UITrackerHud.SetData(state.tracker, BuildTrackerData(state.trackerDone))
    end
    SetLabelText(state.trackerTitle, texts.trackerPanelTitle)
    SetLabelText(state.trackerHint, texts.trackerPanelHint)
    for index, button in ipairs(state.trackerButtons) do
        local label = texts.trackerButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    if state.timers then
        for id, key in pairs(state.timerLabelKeys) do
            local label = texts[key]
            if label then
                UITimerBars.UpdateTimer(state.timers, id, { label = Wide(label) })
            end
        end
    end
    SetLabelText(state.timerTitle, texts.timerPanelTitle)
    SetLabelText(state.timerHint, texts.timerPanelHint)
    for index, button in ipairs(state.timerButtons) do
        local label
        if index == 4 then
            label = state.timerPaused and texts.timerButtonResume or texts.timerButtonPause
        else
            label = texts.timerButtons[index]
        end
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    if state.sliders[1] then
        UISlider.SetLabel(state.sliders[1], Wide(texts.sliderVolume))
    end
    if state.sliders[2] then
        UISlider.SetLabel(state.sliders[2], Wide(texts.sliderDelay))
        UISlider.SetSuffix(state.sliders[2], Wide(texts.sliderSecondsSuffix))
    end
    if state.sliders[3] then
        UISlider.SetLabel(state.sliders[3], Wide(texts.sliderQuality))
    end
    if state.sliders[4] then
        UISlider.SetLabel(state.sliders[4], Wide(texts.sliderOpacity))
    end
    SetLabelText(state.sliderTitle, texts.sliderPanelTitle)
    SetLabelText(state.sliderHint, texts.sliderPanelHint)
    for _, button in ipairs(state.sliderButtons) do
        UITextButton.SetLabel(button, Wide(texts.sliderButtonToggle))
    end
    for index, bar in ipairs(state.progressBars) do
        local label = texts.progressLabels[index]
        if label then
            UIProgressBar.SetLabel(bar, Wide(label))
        end
    end
    SetLabelText(state.progressTitle, texts.progressPanelTitle)
    SetLabelText(state.progressHint, texts.progressPanelHint)
    for index, button in ipairs(state.progressButtons) do
        local label = texts.progressButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    if state.radioGroup1 then
        for _, def in ipairs(texts.radioGroup1Items or {}) do
            UIRadioGroup.SetOptionLabel(state.radioGroup1, def.id, Wide(def.label))
        end
    end
    if state.radioGroup2 then
        for _, def in ipairs(texts.radioGroup2Items or {}) do
            UIRadioGroup.SetOptionLabel(state.radioGroup2, def.id, Wide(def.label))
        end
    end
    SetLabelText(state.radioTitle1, texts.radioGroup1Title)
    SetLabelText(state.radioTitle2, texts.radioGroup2Title)
    RefreshRadioStatus()
    SetLabelText(state.radioTitle, texts.radioPanelTitle)
    SetLabelText(state.radioHint, texts.radioPanelHint)
    for index, button in ipairs(state.radioButtons) do
        local label = texts.radioButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    if state.searchField1 then
        UISearchField.SetPlaceholder(state.searchField1, Wide(texts.searchPlaceholder1))
    end
    if state.searchField2 then
        UISearchField.SetPlaceholder(state.searchField2, Wide(texts.searchPlaceholder2))
        if not state.searchField2UserChanged then
            UISearchField.SetText(state.searchField2, Wide(texts.searchSampleText))
        end
    end
    if state.searchField3 then
        UISearchField.SetPlaceholder(state.searchField3, Wide(texts.searchPlaceholder3))
    end
    SetLabelText(state.searchTitle, texts.searchPanelTitle)
    SetLabelText(state.searchHint, texts.searchPanelHint)
    SetLabelText(state.searchCardTitle, texts.searchCardTitle)
    for index, button in ipairs(state.searchButtons) do
        local label = texts.searchButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    RefreshSearchStatus()
    SetLabelText(state.badgeTitle, texts.badgePanelTitle)
    SetLabelText(state.badgeHint, texts.badgePanelHint)
    SetLabelText(state.badgeCardTitle, texts.badgeCardTitle)
    for index, button in ipairs(state.badgeButtons) do
        local label = texts.badgeButtons[index]
        if label then
            UITextButton.SetLabel(button, Wide(label))
        end
    end
    if state.badgeButtonRaid then
        UITextButton.SetLabel(state.badgeButtonRaid, Wide(texts.badgeTargetRaid))
    end
    if state.badgeButtonLoot then
        UITextButton.SetLabel(state.badgeButtonLoot, Wide(texts.badgeTargetLoot))
    end
    SetLabelText(state.dropdownTitle, texts.dropdownPanelTitle)
    SetLabelText(state.dropdownHint, texts.dropdownPanelHint)
    if state.dropdownButton then
        UITextButton.SetLabel(state.dropdownButton, Wide(texts.dropdownButtonToggle))
    end
    if state.dropdown then
        UIDropdown.SetItems(state.dropdown, BuildDropdownItems())
        UIDropdown.SetPlaceholder(state.dropdown, Wide(texts.dropdownPlaceholder))
    end
    SetLabelText(state.tooltipTitle, texts.tooltipPanelTitle)
    SetLabelText(state.tooltipHint, texts.tooltipPanelHint)
    SetLabelText(state.tooltipLabelHelp, texts.tooltipLabelHelp)
    SetLabelText(state.tooltipLabelZone, texts.tooltipLabelZone)
    if state.tooltipHotButton then
        UITextButton.SetLabel(state.tooltipHotButton, Wide(texts.tooltipZoneButton))
    end
    if state.tooltipHelpShort then
        UITooltip.SetContent(state.tooltipHelpShort, {
            title = Wide(texts.tooltipShortTitle),
            message = Wide(texts.tooltipShortMessage),
        })
    end
    if state.tooltipHelpLong then
        UITooltip.SetContent(state.tooltipHelpLong, {
            title = Wide(texts.tooltipLongTitle),
            message = Wide(texts.tooltipLongMessage),
        })
    end
    if state.tooltipArea then
        UITooltip.SetContent(state.tooltipArea, {
            title = Wide(texts.tooltipZoneTitle),
            message = Wide(texts.tooltipZoneMessage),
        })
    end
    if state.menu then
        UIQuickMenu.SetActionLabel(state.menu, 1, Wide(texts.quickSave))
        UIQuickMenu.SetActionLabel(state.menu, 2, Wide(texts.quickShare))
    end
end

local function ToggleLanguage()
    state.language = state.language == "ru" and "en" or "ru"
    UpdateTexts()
    Log("language=" .. tostring(state.language))
end

local function IsEmptyRawText(raw)
    if raw == nil then return true end
    local ok, plain = pcall(userMods.FromWString, raw)
    if ok and type(plain) == "string" then return plain == "" end
    return raw == ""
end

local function OpenPromptModal()
    local texts = TEXTS[state.language] or TEXTS.ru
    UIModal.Open({
        kind = "prompt",
        title = Wide(texts.modalPromptTitle),
        message = Wide(texts.modalPromptMessage),
        value = Wide(texts.modalPromptValue),
        placeholder = Wide(texts.modalPromptPlaceholder),
        confirmLabel = Wide(texts.modalSave),
        cancelLabel = Wide(texts.modalCancel),
        onConfirm = function(modal, text)
            if IsEmptyRawText(text) then
                UIModal.SetError(modal, Wide(texts.modalPromptError))
                Log("modal prompt: validation failed")
                return false
            end
            Log("modal prompt: confirmed")
            return true
        end,
        onCancel = function()
            Log("modal prompt: cancelled")
        end,
    })
end

local function OpenConfirmModal()
    local texts = TEXTS[state.language] or TEXTS.ru
    UIModal.Open({
        kind = "confirm",
        title = Wide(texts.modalConfirmTitle),
        message = Wide(texts.modalConfirmMessage),
        confirmLabel = Wide(texts.modalDelete),
        cancelLabel = Wide(texts.modalCancel),
        onConfirm = function()
            Log("modal confirm: accepted")
            return true
        end,
        onCancel = function()
            Log("modal confirm: cancelled")
        end,
    })
end

local function OpenContextMenu()
    if not IsValid(state.contextButton) then return end
    local labels = (TEXTS[state.language] or TEXTS.ru).contextItems
    local function Item(index, id, disabled)
        return {
            id = id,
            label = Wide(labels[index]),
            disabled = disabled == true,
            onClick = function(item)
                Log("context: " .. tostring(item and item.id))
            end,
        }
    end
    local items = {
        Item(1, "open"),
        Item(2, "rename"),
        Item(3, "share"),
        Item(4, "delete"),
        Item(5, "disabled", true),
        Item(6, "cancel"),
    }
    UIContextMenu.OpenAt(items, state.contextButton, { width = 190 })
end

local function ShowToast(kind)
    local texts = TEXTS[state.language] or TEXTS.ru
    local toastKind = "info"
    local title, message, duration
    if kind == "success" then
        toastKind = "success"
        title, message, duration = texts.toastSuccessTitle, texts.toastSuccessMessage, 4000
    elseif kind == "warning" then
        toastKind = "warning"
        title, message, duration = texts.toastWarningTitle, texts.toastWarningMessage, 5000
    elseif kind == "error" then
        toastKind = "error"
        title, message, duration = texts.toastErrorTitle, texts.toastErrorMessage, 6000
    elseif kind == "sticky" then
        toastKind = "warning"
        title, message, duration = texts.toastStickyTitle, texts.toastStickyMessage, 0
    else
        kind = "info"
        toastKind = "info"
        title, message, duration = texts.toastInfoTitle, texts.toastInfoMessage, 5000
    end
    local toast = UIToast.Show({
        kind = toastKind,
        title = Wide(title),
        message = Wide(message),
        duration = duration,
        onClose = function(root, reason)
            Log("toast closed: " .. tostring(kind) .. " reason=" .. tostring(reason))
        end,
    })
    if toast then
        Log("toast shown: " .. kind)
    end
end

local function ShowAnnouncementQueue()
    local texts = TEXTS[state.language] or TEXTS.ru
    UIAnnouncement.Clear(true)
    local kinds = { "info", "success", "warning" }
    local defs = texts.announcementQueue or {}
    for index, def in ipairs(defs) do
        local kind = kinds[index] or "warning"
        local label = "queue " .. tostring(index) .. "/" .. tostring(#defs)
        UIAnnouncement.Show({
            kind = kind,
            title = Wide(def.title),
            message = Wide(def.message),
            duration = 1600,
            onShow = function()
                Log("announcement shown: " .. label)
            end,
            onHide = function(root, reason)
                Log("announcement hidden: " .. label .. " reason=" .. tostring(reason))
            end,
        })
    end
    Log("announcement queue: " .. tostring(#defs))
end

local function ShowAnnouncement(kind)
    local texts = TEXTS[state.language] or TEXTS.ru
    local annKind, title, message, duration
    if kind == "success" then
        annKind, title, message, duration = "success", texts.announcementSuccessTitle, texts.announcementSuccessMessage, 3000
    elseif kind == "warning" then
        annKind, title, message, duration = "warning", texts.announcementWarningTitle, texts.announcementWarningMessage, 3500
    elseif kind == "danger" then
        annKind, title, message, duration = "danger", texts.announcementDangerTitle, texts.announcementDangerMessage, 4000
    else
        kind = "info"
        annKind, title, message, duration = "info", texts.announcementInfoTitle, texts.announcementInfoMessage, 3000
    end
    local ok = UIAnnouncement.Show({
        kind = annKind,
        title = Wide(title),
        message = Wide(message),
        duration = duration,
        onShow = function()
            Log("announcement shown: " .. kind)
        end,
        onHide = function(root, reason)
            Log("announcement hidden: " .. kind .. " reason=" .. tostring(reason))
        end,
    })
    if ok then
        Log("announcement requested: " .. kind)
    end
end

local function ToggleTracker()
    if state.tracker then
        UITrackerHud.Toggle(state.tracker)
    end
end

local function CompleteTracker()
    if not state.tracker then return end
    state.trackerDone = true
    state.trackerNoReminder = false
    UITrackerHud.SetData(state.tracker, BuildTrackerData(true))
    Log("tracker: completed")
end

local function ResetTracker()
    if not state.tracker then return end
    state.trackerDone = false
    state.trackerNoReminder = false
    UITrackerHud.SetData(state.tracker, BuildTrackerData(false))
    Log("tracker: reset")
end

local function ClearTrackerReminder()
    if not state.tracker then return end
    state.trackerNoReminder = true
    UITrackerHud.SetData(state.tracker, BuildTrackerData(state.trackerDone))
    Log("tracker: reminder hidden")
end

local function RefreshTimerPauseButton()
    if not state.timerButtons[4] then return end
    local texts = TEXTS[state.language] or TEXTS.ru
    local label = state.timerPaused and texts.timerButtonResume or texts.timerButtonPause
    UITextButton.SetLabel(state.timerButtons[4], Wide(label))
end

local function GetDemoSpellIcon(index)
    local okBook, book = pcall(function() return avatar.GetSpellBook() end)
    if not okBook or type(book) ~= "table" or #book == 0 then return nil end
    local pos = ((index - 1) % #book) + 1
    local okIcon, icon = pcall(function() return spellLib.GetIcon(book[pos]) end)
    if okIcon then return icon end
    return nil
end

local function AddTimerDemo(textKey, duration, kind, fixedId)
    if not state.timers then return end
    local id
    if fixedId then
        id = fixedId
    else
        state.timerAddIndex = state.timerAddIndex + 1
        id = "auto_" .. tostring(state.timerAddIndex)
    end
    local texts = TEXTS[state.language] or TEXTS.ru
    local label = texts[textKey] or textKey
    state.timerLabelKeys[id] = textKey
    state.timerIconIndex = state.timerIconIndex + 1
    local icon = GetDemoSpellIcon(state.timerIconIndex)
    local result = UITimerBars.AddTimer(state.timers, {
        id = id,
        label = Wide(label),
        duration = duration,
        kind = kind,
        icon = icon,
        onExpire = function(expiredId)
            state.timerLabelKeys[expiredId] = nil
            Log("timerbars expire: " .. tostring(expiredId))
        end,
    })
    if result then
        Log("timerbars add: " .. tostring(result) .. " " .. tostring(duration) .. "ms icon=" .. tostring(icon ~= nil))
    end
end

local function ToggleTimerPause()
    if not state.timers then return end
    state.timerPaused = not state.timerPaused
    UITimerBars.SetPaused(state.timers, state.timerPaused)
    RefreshTimerPauseButton()
    Log("timerbars paused=" .. tostring(state.timerPaused))
end

local function ClearTimers()
    if not state.timers then return end
    UITimerBars.Clear(state.timers)
    state.timerLabelKeys = {}
    Log("timerbars clear")
end

local function ToggleSliderDisabled()
    if not state.sliders[4] then return end
    state.sliderDisabled = not state.sliderDisabled
    UISlider.SetEnabled(state.sliders[4], not state.sliderDisabled)
    Log("slider disabled=" .. tostring(state.sliderDisabled))
end

local PROGRESS_DEFAULTS = { 65, 100, 40, 18 }

local function ResetProgressDemo()
    if not state.progressBars then return end
    for index, bar in ipairs(state.progressBars) do
        UIProgressBar.SetValue(bar, PROGRESS_DEFAULTS[index] or 0)
    end
    Log("progress: reset")
end

local function RandomizeProgressDemo()
    if not state.progressBars then return end
    for _, bar in ipairs(state.progressBars) do
        UIProgressBar.SetValue(bar, math.random(5, 100))
    end
    Log("progress: randomized")
end

local function ToggleProgressDisabled()
    if not state.progressBars[4] then return end
    state.progressDisabled = not state.progressDisabled
    UIProgressBar.SetEnabled(state.progressBars[4], not state.progressDisabled)
    Log("progress disabled=" .. tostring(state.progressDisabled))
end

local function PickRandomRadioOption(group)
    if not group then return end
    local allowed = {}
    for _, option in ipairs(UIRadioGroup.GetOptions(group)) do
        if not option.disabled then
            allowed[#allowed + 1] = option.id
        end
    end
    if #allowed == 0 then return end
    UIRadioGroup.SetSelected(group, allowed[math.random(1, #allowed)])
end

local function RandomizeRadioDemo()
    PickRandomRadioOption(state.radioGroup1)
    PickRandomRadioOption(state.radioGroup2)
    Log("radiogroup: randomized")
end

local function ToggleRadioDisabled()
    if not state.radioGroup1 and not state.radioGroup2 then return end
    state.radioDisabled = not state.radioDisabled
    if state.radioGroup1 then
        UIRadioGroup.SetEnabled(state.radioGroup1, not state.radioDisabled)
    end
    if state.radioGroup2 then
        UIRadioGroup.SetEnabled(state.radioGroup2, not state.radioDisabled)
    end
    Log("radiogroup disabled=" .. tostring(state.radioDisabled))
end

local BADGE_DEFAULT_KINDS = { "info", "success", "danger", "warning", "neutral" }

local function ApplyBadgeKinds()
    if not state.badges then return end
    local count = #BADGE_DEFAULT_KINDS
    for index, badge in ipairs(state.badges) do
        local kindIndex = ((index - 1 + (state.badgeColorOffset or 0)) % count) + 1
        UIBadge.SetKind(badge, BADGE_DEFAULT_KINDS[kindIndex])
    end
end

local function CycleBadgeColors()
    if not state.badges or #state.badges == 0 then return end
    state.badgeColorOffset = ((state.badgeColorOffset or 0) + 1) % #BADGE_DEFAULT_KINDS
    ApplyBadgeKinds()
    Log("badge: colors cycled offset=" .. tostring(state.badgeColorOffset))
end

local function ResetBadgeDemo()
    state.badgeColorOffset = 0
    state.badgeVisible = true
    ApplyBadgeKinds()
    for _, badge in ipairs(state.badges or {}) do
        UIBadge.SetVisible(badge, true)
    end
    Log("badge: reset")
end

local function ToggleBadgeVisibility()
    if not state.badges or #state.badges == 0 then return end
    state.badgeVisible = not state.badgeVisible
    for _, badge in ipairs(state.badges) do
        UIBadge.SetVisible(badge, state.badgeVisible)
    end
    Log("badge visible=" .. tostring(state.badgeVisible))
end

local function NotifySearchEvent(tag, key, plain)
    state.searchLastEventKey = key
    RefreshSearchStatus()
    local suffix = plain ~= nil and (" text=" .. tostring(plain)) or ""
    Log("search " .. tostring(tag) .. ": " .. tostring(key) .. suffix)
end

local function FillSearchSample()
    if not state.searchField1 then return end
    local texts = TEXTS[state.language] or TEXTS.ru
    UISearchField.SetText(state.searchField1, Wide(texts.searchSampleText))
    UISearchField.Focus(state.searchField1)
    Log("search: sample filled")
end

local function ClearSearchDemo()
    if state.searchField1 then UISearchField.Clear(state.searchField1) end
    if state.searchField2 then UISearchField.Clear(state.searchField2) end
    state.searchField2UserChanged = true
    NotifySearchEvent("panel", "clear", nil)
end

local function ToggleDropdownDisabled()
    if not state.dropdown then return end
    state.dropdownDisabled = not state.dropdownDisabled
    UIDropdown.SetEnabled(state.dropdown, not state.dropdownDisabled)
    Log("dropdown disabled=" .. tostring(state.dropdownDisabled))
end

local function BuildDemo()
    ClearDynamic()
    UIToast.Configure({ anchor = "top-right", margin = 16, gap = 8, width = 340 })
    UIAnnouncement.Configure({ anchor = "top-center", margin = 36, width = 560 })

    local window = UIWindow.Create({
        name = "UIRefMainWindow",
        title = Wide((TEXTS[state.language] or TEXTS.ru).windowTitle),
        languageLabel = state.language == "ru" and "RU" or "EN",
        dragKey = "UIReference.MainWindow",
        onClose = function(win)
            UIWindow.Hide(win)
            UpdateLauncherState()
        end,
        onToggleLanguage = function()
            ToggleLanguage()
        end,
    })
    if not window then return false end
    state.window = window

    local content = UIWindow.GetContent(window)
    local texts = TEXTS[state.language] or TEXTS.ru
    local tabs = nil
    if content then
        tabs = Remember(UITabs.Create(content, "UIRefTabs", 0, 0, 844, 510, {
            tabs = {
                { id = "buttons", label = Wide(texts.tabButtons) },
                { id = "fields", label = Wide(texts.tabFields) },
                { id = "radio", label = Wide(texts.tabRadio) },
                { id = "search", label = Wide(texts.tabSearch) },
                { id = "lists", label = Wide(texts.tabLists) },
                { id = "settings", label = Wide(texts.tabSettings) },
                { id = "timers", label = Wide(texts.tabTimers) },
                { id = "sliders", label = Wide(texts.tabSliders) },
                { id = "progress", label = Wide(texts.tabProgress) },
                { id = "badges", label = Wide(texts.tabBadges) },
                { id = "tooltips", label = Wide(texts.tabTooltips) },
            },
            selectedId = state.tabId or "buttons",
            onChange = function(id)
                state.tabId = id
                Log("tab: " .. tostring(id))
            end,
        }))
    end
    if not tabs then
        UIWindow.Destroy(window)
        state.window = nil
        return false
    end
    state.tabs = tabs
    state.tabId = UITabs.GetSelected(tabs) or "buttons"
    local tabsContent = UITabs.GetContent(tabs)
    local function CreatePage(id, pageName)
        local page = Remember(CreateFromGroup(DEMO_GROUP, "Page", tabsContent, pageName, 0, 0, 844, 466))
        if page then UITabs.SetPage(tabs, id, page) end
        return page
    end
    local buttonsPage = CreatePage("buttons", "DemoButtonsPage")
    local fieldsPage = CreatePage("fields", "DemoFieldsPage")
    local radioPage = CreatePage("radio", "DemoRadioPage")
    local searchPage = CreatePage("search", "DemoSearchPage")
    local listsPage = CreatePage("lists", "DemoListsPage")
    local settingsPage = CreatePage("settings", "DemoSettingsPage")
    local timersPage = CreatePage("timers", "DemoTimersPage")
    local slidersPage = CreatePage("sliders", "DemoSlidersPage")
    local progressPage = CreatePage("progress", "DemoProgressPage")
    local badgesPage = CreatePage("badges", "DemoBadgesPage")
    local tooltipsPage = CreatePage("tooltips", "DemoTooltipsPage")
    if not (buttonsPage and fieldsPage and radioPage and searchPage and listsPage and settingsPage and timersPage and slidersPage and progressPage and badgesPage and tooltipsPage) then
        UIWindow.Destroy(window)
        state.window = nil
        return false
    end

    local panel = Remember(CreateFromGroup(DEMO_GROUP, "Panel", buttonsPage, "DemoPanel", 16, 16, 336, 158))
    if not panel then
        UIWindow.Destroy(window)
        state.window = nil
        return false
    end
    state.panel = panel
    state.title = Try(function() return panel:GetChildChecked("DemoTitle", false) end)
    state.hint = Try(function() return panel:GetChildChecked("DemoHint", false) end)

    local launcher = Remember(IconButton32.Create(nil, "UIRefLauncher", 40, 40))
    if launcher then
        pcall(function() launcher:SetPriority(600) end)
        state.launcher = launcher
        local dragOk = IconButton32.EnableDrag(launcher, "UIReference.Launcher")
        Log("launcher: DnD=" .. tostring(dragOk))
        IconButton32.BindClick(launcher, function()
            if state.window then
                UIWindow.Toggle(state.window)
                UpdateLauncherState()
            end
        end)
        IconButton32.SetSelected(launcher, true)
    end

    for index, def in ipairs(DEFS) do
        local x = 8 + (index - 1) * 60

        local caption = Remember(CreateFromGroup(
            DEMO_GROUP, "Caption", panel,
            "UIRefCaption" .. tostring(index), x, 124, 56, 20
        ))
        if caption then
            state.captions[#state.captions + 1] = caption
        end

        local button = Remember(IconButton32.Create(panel, "UIRefIconButton" .. tostring(index), x + 12, 84))
        if button then
            if def.variant == 1 then
                IconButton32.SetSelected(button, true)
            end
            if def.text ~= nil then
                IconButton32.SetText(button, def.text)
            end
            if def.disabled then
                IconButton32.SetEnabled(button, false)
            else
                IconButton32.BindClick(button, function(clicked)
                    local selected = IconButton32.IsSelected(clicked)
                    IconButton32.SetSelected(clicked, not selected)
                    Log("icon button " .. tostring(clicked:GetId()) .. " selected=" .. tostring(not selected))
                end)
            end
        end
    end

    local textPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "TextButtonPanel", buttonsPage,
        "DemoTextPanel", 368, 16, 460, 158
    ))
    if textPanel then
        state.textPanel = textPanel
        state.textTitle = Try(function() return textPanel:GetChildChecked("DemoTextPanelTitle", false) end)
        state.textHint = Try(function() return textPanel:GetChildChecked("DemoTextPanelHint", false) end)
        local defs = {
            { selected = false, danger = false, disabled = false, toggle = true },
            { selected = true,  danger = false, disabled = false, toggle = true },
            { selected = false, danger = true,  disabled = false, toggle = false },
            { selected = false, danger = false, disabled = true,  toggle = false },
            { selected = true,  danger = false, disabled = false, toggle = true },
            { selected = false, danger = false, disabled = false, toggle = false },
        }
        for index, def in ipairs(defs) do
            local col = (index - 1) % 3
            local row = math.floor((index - 1) / 3)
            local x = 16 + col * 132
            local y = 72 + row * 40
            local button = Remember(UITextButton.Create(
                textPanel, "UIRefTextButton" .. tostring(index), x, y, 120,
                {
                    label = Wide((TEXTS[state.language] or TEXTS.ru).textLabels[index]),
                    selected = def.selected,
                    danger = def.danger,
                    disabled = def.disabled,
                }
            ))
            if button then
                state.textButtons[#state.textButtons + 1] = button
                if not def.disabled then
                    UITextButton.BindClick(button, function(clicked)
                        if def.toggle then
                            local selected = UITextButton.IsSelected(clicked)
                            UITextButton.SetSelected(clicked, not selected)
                            Log("text button " .. tostring(index) .. " selected=" .. tostring(not selected))
                        else
                            Log("text button " .. tostring(index) .. " clicked")
                        end
                    end)
                end
            end
        end
    end

    local checkPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "CheckboxPanel", fieldsPage,
        "DemoCheckPanel", 16, 16, 210, 120
    ))
    if checkPanel then
        state.checkPanel = checkPanel
        state.checkTitle = Try(function() return checkPanel:GetChildChecked("DemoCheckPanelTitle", false) end)
        state.checkHint = Try(function() return checkPanel:GetChildChecked("DemoCheckPanelHint", false) end)
        local checkDefs = {
            { checked = false, disabled = false },
            { checked = true,  disabled = false },
            { checked = true,  disabled = true },
        }
        for index, def in ipairs(checkDefs) do
            local capX = 12 + (index - 1) * 60
            local caption = Remember(CreateFromGroup(
                DEMO_GROUP, "Caption", checkPanel,
                "UIRefCheckCaption" .. tostring(index), capX, 88, 56, 20
            ))
            if caption then
                state.checkCaptions[#state.checkCaptions + 1] = caption
            end
            local checkbox = Remember(UICheckbox.Create(
                checkPanel, "UIRefCheckbox" .. tostring(index), capX + 20, 64,
                def.checked, { disabled = def.disabled }
            ))
            if checkbox then
                state.checkboxes[#state.checkboxes + 1] = checkbox
                if not def.disabled then
                    UICheckbox.BindChange(checkbox, function(button, checked)
                        Log("checkbox " .. tostring(index) .. " checked=" .. tostring(checked))
                    end)
                end
            end
        end
    end

    local inputPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "InputPanel", fieldsPage,
        "DemoInputPanel", 242, 16, 400, 120
    ))
    if inputPanel then
        state.inputPanel = inputPanel
        state.inputTitle = Try(function() return inputPanel:GetChildChecked("DemoInputPanelTitle", false) end)
        state.inputHint = Try(function() return inputPanel:GetChildChecked("DemoInputPanelHint", false) end)
        local first = Remember(UIInput.Create(inputPanel, "UIRefInput1", 16, 64, 180, {
            placeholder = Wide((TEXTS[state.language] or TEXTS.ru).inputPlaceholder),
            text = "",
        }))
        local second = Remember(UIInput.Create(inputPanel, "UIRefInput2", 204, 64, 180, {
            placeholder = "Example",
            text = "Example",
        }))
        if first then
            state.inputs[#state.inputs + 1] = first
            UIInput.BindEnter(first, function() Log("input 1: Enter") end)
            UIInput.BindEscape(first, function() Log("input 1: Escape") end)
        end
        if second then
            state.inputs[#state.inputs + 1] = second
            UIInput.BindEnter(second, function() Log("input 2: Enter") end)
            UIInput.BindEscape(second, function() Log("input 2: Escape") end)
        end
    end

    local contextPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "ContextPanel", fieldsPage,
        "DemoContextPanel", 658, 16, 170, 120
    ))
    if contextPanel then
        state.contextPanel = contextPanel
        state.contextTitle = Try(function() return contextPanel:GetChildChecked("DemoContextPanelTitle", false) end)
        local openButton = Remember(UITextButton.Create(contextPanel, "UIRefContextButton", 25, 56, 120, {
            label = Wide((TEXTS[state.language] or TEXTS.ru).contextButton),
        }))
        if openButton then
            state.contextButton = openButton
            UITextButton.BindClick(openButton, function() OpenContextMenu() end)
        end
    end

    local toastPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "ToastPanel", fieldsPage,
        "DemoToastPanel", 16, 148, 812, 114
    ))
    if toastPanel then
        state.toastPanel = toastPanel
        state.toastTitle = Try(function() return toastPanel:GetChildChecked("DemoToastPanelTitle", false) end)
        state.toastHint = Try(function() return toastPanel:GetChildChecked("DemoToastPanelHint", false) end)
        local toastTexts = TEXTS[state.language] or TEXTS.ru
        local toastKinds = { "info", "success", "warning", "error", "sticky" }
        for index = 1, 5 do
            local button = Remember(UITextButton.Create(
                toastPanel, "UIRefToastButton" .. tostring(index),
                16 + (index - 1) * 128, 64, 120,
                { label = Wide(toastTexts.toastButtons[index]) }
            ))
            if button then
                state.toastButtons[#state.toastButtons + 1] = button
                local kind = toastKinds[index]
                UITextButton.BindClick(button, function() ShowToast(kind) end)
            end
        end
    end

    local announcementPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "AnnouncementPanel", fieldsPage,
        "DemoAnnouncementPanel", 16, 274, 812, 126
    ))
    if announcementPanel then
        state.announcementPanel = announcementPanel
        state.announcementTitle = Try(function() return announcementPanel:GetChildChecked("DemoAnnouncementPanelTitle", false) end)
        state.announcementHint = Try(function() return announcementPanel:GetChildChecked("DemoAnnouncementPanelHint", false) end)
        local annTexts = TEXTS[state.language] or TEXTS.ru
        local annKinds = { "info", "success", "warning", "danger", "queue" }
        for index = 1, 5 do
            local button = Remember(UITextButton.Create(
                announcementPanel, "UIRefAnnouncementButton" .. tostring(index),
                16 + (index - 1) * 128, 64, 120,
                { label = Wide(annTexts.announcementButtons[index]) }
            ))
            if button then
                state.announcementButtons[#state.announcementButtons + 1] = button
                local kind = annKinds[index]
                UITextButton.BindClick(button, function()
                    if kind == "queue" then
                        ShowAnnouncementQueue()
                    else
                        ShowAnnouncement(kind)
                    end
                end)
            end
        end
    end

    local radioTexts = TEXTS[state.language] or TEXTS.ru
    local radioPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderPanel", radioPage,
        "DemoRadioPanel", 16, 16, 812, 118
    ))
    if radioPanel then
        state.radioPanel = radioPanel
        state.radioTitle = Try(function() return radioPanel:GetChildChecked("DemoSliderPanelTitle", false) end)
        state.radioHint = Try(function() return radioPanel:GetChildChecked("DemoSliderPanelHint", false) end)
        local buttonXs = { 16, 232 }
        local buttonWidths = { 200, 220 }
        for index = 1, 2 do
            local button = Remember(UITextButton.Create(
                radioPanel, "UIRefRadioButton" .. tostring(index),
                buttonXs[index], 64, buttonWidths[index],
                { label = Wide(radioTexts.radioButtons[index]) }
            ))
            if button then
                state.radioButtons[#state.radioButtons + 1] = button
                if index == 1 then
                    UITextButton.BindClick(button, function() RandomizeRadioDemo() end)
                else
                    UITextButton.BindClick(button, function() ToggleRadioDisabled() end)
                end
            end
        end
    end
    local radioArea = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderArea", radioPage,
        "DemoRadioArea", 16, 148, 812, 264
    ))
    if radioArea then
        state.radioDisabled = false
        state.radioTitle1 = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", radioArea,
            "UIRefRadioTitle1", 24, 18, 360, 22
        ))
        state.radioTitle2 = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", radioArea,
            "UIRefRadioTitle2", 428, 18, 360, 22
        ))
        state.radioGroup1 = UIRadioGroup.Create(radioArea, "UIRefRadioGroup1", 24, 48, 360, {
            items = BuildRadioItems("radioGroup1Items"),
            selectedId = "auto",
            onChange = function(root, id)
                Log("radiogroup 1 selected: " .. tostring(id))
                RefreshRadioStatus()
            end,
        })
        state.radioGroup2 = UIRadioGroup.Create(radioArea, "UIRefRadioGroup2", 428, 48, 360, {
            items = BuildRadioItems("radioGroup2Items"),
            selectedId = "always",
            onChange = function(root, id)
                Log("radiogroup 2 selected: " .. tostring(id))
                RefreshRadioStatus()
            end,
        })
        state.radioStatus1 = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", radioArea,
            "UIRefRadioStatus1", 24, 230, 360, 22
        ))
        state.radioStatus2 = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", radioArea,
            "UIRefRadioStatus2", 428, 230, 360, 22
        ))
    end

    local searchTexts = TEXTS[state.language] or TEXTS.ru
    local searchPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderPanel", searchPage,
        "DemoSearchPanel", 16, 16, 812, 118
    ))
    if searchPanel then
        state.searchPanel = searchPanel
        state.searchTitle = Try(function() return searchPanel:GetChildChecked("DemoSliderPanelTitle", false) end)
        state.searchHint = Try(function() return searchPanel:GetChildChecked("DemoSliderPanelHint", false) end)
        local buttonXs = { 16, 232 }
        local buttonWidths = { 200, 160 }
        for index = 1, 2 do
            local button = Remember(UITextButton.Create(
                searchPanel, "UIRefSearchButton" .. tostring(index),
                buttonXs[index], 64, buttonWidths[index],
                { label = Wide(searchTexts.searchButtons[index]) }
            ))
            if button then
                state.searchButtons[#state.searchButtons + 1] = button
                if index == 1 then
                    UITextButton.BindClick(button, function() FillSearchSample() end)
                else
                    UITextButton.BindClick(button, function() ClearSearchDemo() end)
                end
            end
        end
    end
    local searchArea = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderArea", searchPage,
        "DemoSearchArea", 16, 148, 812, 206
    ))
    if searchArea then
        state.searchArea = searchArea
        state.searchCardTitle = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", searchArea,
            "UIRefSearchCardTitle", 24, 16, 420, 22
        ))
        local function BindSearchDemo(field, tag)
            if not field then return end
            UISearchField.BindChange(field, function(root, raw, plain)
                if tag == "field2" then
                    state.searchField2UserChanged = true
                end
                Log("search " .. tostring(tag) .. " change: " .. tostring(plain))
            end)
            UISearchField.BindSubmit(field, function(root, raw, plain)
                NotifySearchEvent(tag, "submit", plain)
            end)
            UISearchField.BindClear(field, function(root)
                NotifySearchEvent(tag, "clear", nil)
            end)
            UISearchField.BindEscape(field, function(root, cleared)
                NotifySearchEvent(tag, "escape", nil)
            end)
            UISearchField.BindFocus(field, function(root, focused)
                NotifySearchEvent(tag, focused and "focus" or "blur", nil)
            end)
        end
        state.searchField1 = UISearchField.Create(searchArea, "UIRefSearchField1", 24, 48, 360, {
            placeholder = Wide(searchTexts.searchPlaceholder1),
            text = "",
        })
        if state.searchField1 then
            state.searchFields[#state.searchFields + 1] = state.searchField1
            BindSearchDemo(state.searchField1, "field1")
        end
        state.searchField2UserChanged = false
        state.searchField2 = UISearchField.Create(searchArea, "UIRefSearchField2", 428, 48, 360, {
            placeholder = Wide(searchTexts.searchPlaceholder2),
            text = Wide(searchTexts.searchSampleText),
        })
        if state.searchField2 then
            state.searchFields[#state.searchFields + 1] = state.searchField2
            BindSearchDemo(state.searchField2, "field2")
        end
        state.searchField3 = UISearchField.Create(searchArea, "UIRefSearchField3", 24, 96, 360, {
            placeholder = Wide(searchTexts.searchPlaceholder3),
            text = "",
            disabled = true,
        })
        if state.searchField3 then
            state.searchFields[#state.searchFields + 1] = state.searchField3
        end
        state.searchStatus = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", searchArea,
            "UIRefSearchStatus", 24, 152, 760, 22
        ))
    end

    local badgeTexts = TEXTS[state.language] or TEXTS.ru
    local badgePanel = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderPanel", badgesPage,
        "DemoBadgePanel", 16, 16, 812, 118
    ))
    if badgePanel then
        state.badgePanel = badgePanel
        state.badgeTitle = Try(function() return badgePanel:GetChildChecked("DemoSliderPanelTitle", false) end)
        state.badgeHint = Try(function() return badgePanel:GetChildChecked("DemoSliderPanelHint", false) end)
        local buttonXs = { 16, 184, 352 }
        local buttonWidths = { 160, 160, 210 }
        for index = 1, 3 do
            local button = Remember(UITextButton.Create(
                badgePanel, "UIRefBadgeButton" .. tostring(index),
                buttonXs[index], 64, buttonWidths[index],
                { label = Wide(badgeTexts.badgeButtons[index]) }
            ))
            if button then
                state.badgeButtons[#state.badgeButtons + 1] = button
                if index == 1 then
                    UITextButton.BindClick(button, function() CycleBadgeColors() end)
                elseif index == 2 then
                    UITextButton.BindClick(button, function() ResetBadgeDemo() end)
                else
                    UITextButton.BindClick(button, function() ToggleBadgeVisibility() end)
                end
            end
        end
    end
    local badgeArea = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderArea", badgesPage,
        "DemoBadgeArea", 16, 148, 812, 146
    ))
    if badgeArea then
        state.badgeArea = badgeArea
        state.badgeColorOffset = 0
        state.badgeVisible = true
        state.badgeCardTitle = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", badgeArea,
            "UIRefBadgeCardTitle", 24, 16, 420, 22
        ))
        local iconTexts = { "T", "M", "!" }
        local iconXs = { 40, 116, 192 }
        local icons = {}
        for index = 1, 3 do
            local icon = Remember(IconButton32.Create(
                badgeArea, "UIRefBadgeTargetIcon" .. tostring(index),
                iconXs[index], 62
            ))
            if icon then
                IconButton32.SetText(icon, iconTexts[index])
                IconButton32.BindClick(icon, function(clicked)
                    local selected = IconButton32.IsSelected(clicked)
                    IconButton32.SetSelected(clicked, not selected)
                    Log("badge target icon " .. tostring(index) .. " clicked")
                end)
                icons[index] = icon
            end
        end
        local raidButton = Remember(UITextButton.Create(
            badgeArea, "UIRefBadgeTargetRaid", 300, 62, 150,
            { label = Wide(badgeTexts.badgeTargetRaid) }
        ))
        if raidButton then
            state.badgeButtonRaid = raidButton
            UITextButton.BindClick(raidButton, function(clicked)
                local selected = UITextButton.IsSelected(clicked)
                UITextButton.SetSelected(clicked, not selected)
                Log("badge target raid clicked")
            end)
        end
        local lootButton = Remember(UITextButton.Create(
            badgeArea, "UIRefBadgeTargetLoot", 490, 62, 150,
            { label = Wide(badgeTexts.badgeTargetLoot) }
        ))
        if lootButton then
            state.badgeButtonLoot = lootButton
            UITextButton.BindClick(lootButton, function(clicked)
                local selected = UITextButton.IsSelected(clicked)
                UITextButton.SetSelected(clicked, not selected)
                Log("badge target loot clicked")
            end)
        end
        local badgeDefs = {
            { target = icons[1], name = "UIRefBadgeInfo", kind = "info" },
            { target = icons[2], name = "UIRefBadgeSuccess", kind = "success" },
            { target = icons[3], name = "UIRefBadgeDanger", kind = "danger" },
            { target = raidButton, name = "UIRefBadgeWarning", kind = "warning" },
            { target = lootButton, name = "UIRefBadgeNeutral", kind = "neutral", corner = "bottom-right" },
        }
        for _, def in ipairs(badgeDefs) do
            if def.target then
                local badge = UIBadge.Attach(def.target, {
                    parent = badgeArea,
                    name = def.name,
                    mode = "dot",
                    kind = def.kind,
                    corner = def.corner,
                })
                if badge then
                    state.badges[#state.badges + 1] = badge
                end
            end
        end
    end

    local modalPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "ModalDemoPanel", buttonsPage,
        "DemoModalPanel", 16, 190, 154, 120
    ))
    if modalPanel then
        state.modalPanel = modalPanel
        state.modalTitle = Try(function() return modalPanel:GetChildChecked("DemoModalPanelTitle", false) end)
        local labels = (TEXTS[state.language] or TEXTS.ru).modalButtons
        local promptButton = Remember(UITextButton.Create(modalPanel, "UIRefModalPromptButton", 17, 44, 120, {
            label = Wide(labels[1]),
        }))
        local confirmButton = Remember(UITextButton.Create(modalPanel, "UIRefModalConfirmButton", 17, 80, 120, {
            label = Wide(labels[2]),
        }))
        if promptButton then
            state.modalButtons[#state.modalButtons + 1] = promptButton
            UITextButton.BindClick(promptButton, function() OpenPromptModal() end)
        end
        if confirmButton then
            state.modalButtons[#state.modalButtons + 1] = confirmButton
            UITextButton.BindClick(confirmButton, function() OpenConfirmModal() end)
        end
    end

    local trackerPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "TrackerPanel", buttonsPage,
        "DemoTrackerPanel", 186, 190, 540, 126
    ))
    if trackerPanel then
        state.trackerPanel = trackerPanel
        state.trackerTitle = Try(function() return trackerPanel:GetChildChecked("DemoTrackerPanelTitle", false) end)
        state.trackerHint = Try(function() return trackerPanel:GetChildChecked("DemoTrackerPanelHint", false) end)
        local trackerTexts = TEXTS[state.language] or TEXTS.ru
        local trackerActions = { ToggleTracker, CompleteTracker, ResetTracker, ClearTrackerReminder }
        for index = 1, 4 do
            local button = Remember(UITextButton.Create(
                trackerPanel, "UIRefTrackerButton" .. tostring(index),
                16 + (index - 1) * 128, 64, 120,
                { label = Wide(trackerTexts.trackerButtons[index]) }
            ))
            if button then
                state.trackerButtons[#state.trackerButtons + 1] = button
                local action = trackerActions[index]
                UITextButton.BindClick(button, function() action() end)
            end
        end
    end

    local listPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "ListPanel", listsPage,
        "DemoListPanel", 16, 16, 376, 150
    ))
    if listPanel then
        state.listPanel = listPanel
        state.listTitle = Try(function() return listPanel:GetChildChecked("DemoListPanelTitle", false) end)
        state.listHint = Try(function() return listPanel:GetChildChecked("DemoListPanelHint", false) end)
        state.list = Remember(UIList.Create(listPanel, "UIRefList", 16, 58, 344, 78, {
            items = BuildListItems(),
            selectedId = "r1",
            onSelect = function(id, item)
                Log("list selected: " .. tostring(id) .. " item=" .. tostring(item and item.id))
            end,
        }))
    end

    local mdTexts = TEXTS[state.language] or TEXTS.ru
    state.md = UIMasterDetail.Create(listsPage, "UIRefMasterDetail", 408, 16, 420, 150, {
        title = Wide(mdTexts.mdTitle),
        emptyText = Wide(mdTexts.mdEmpty),
        items = BuildMasterItems(),
        selectedId = "md1",
        onSelect = function(id, item)
            Log("masterdetail selected: " .. tostring(id) .. " title=" .. tostring(item and item.title ~= nil))
        end,
        actions = {
            {
                id = "open",
                label = Wide(mdTexts.mdAction),
                width = 96,
                onClick = function(action, item)
                    Log("masterdetail action on: " .. tostring(item and item.id))
                end,
            },
        },
    })

    local accTexts = TEXTS[state.language] or TEXTS.ru
    local accIds = { "ua", "ub", "uc" }
    local accHeights = { 70, 44, 44 }
    local accCards = {}
    for index = 1, 3 do
        local def = (accTexts.accordion or {})[index]
        if def then
            accCards[index] = {
                id = accIds[index],
                title = Wide(def.title),
                bodyHeight = accHeights[index],
                expanded = index == 1,
            }
        end
    end
    state.acc = UIAccordion.Create(listsPage, "UIRefAccordion", 16, 182, 812, {
        cards = accCards,
        onToggle = function(id, expanded)
            Log("accordion: " .. tostring(id) .. " expanded=" .. tostring(expanded))
        end,
    })
    if state.acc then
        for index = 1, 3 do
            local body = UIAccordion.GetBody(state.acc, accIds[index])
            if body then
                local entry = {}
                entry.desc = Remember(CreateFromGroup(
                    DEMO_GROUP, "AccordionText", body,
                    "UIRefAccDesc" .. tostring(index), 12, 7, 788, 28
                ))
                if index == 1 then
                    entry.checkbox = Remember(UICheckbox.Create(body, "UIRefAccCheckbox", 12, 44, true))
                    entry.label = Remember(CreateFromGroup(
                        DEMO_GROUP, "AccordionLabel", body,
                        "UIRefAccLabel", 36, 41, 760, 22
                    ))
                    if entry.checkbox then
                        UICheckbox.BindChange(entry.checkbox, function(button, checked)
                            Log("accordion checkbox checked=" .. tostring(checked))
                        end)
                    end
                end
                state.accTexts[index] = entry
            end
        end
    end

    local hudTexts = TEXTS[state.language] or TEXTS.ru
    state.hud = UIHud.Create(nil, "UIRefHud", 24, 96, 330, {
        title = Wide(hudTexts.hudTitle),
        bodyHeight = 86,
        dragKey = "UIReference.Hud",
        priority = 550,
        onToggle = function(collapsed)
            Log("hud collapsed=" .. tostring(collapsed))
        end,
    })
    if state.hud then
        local hudContent = UIHud.GetContent(state.hud)
        if hudContent then
            state.hudLine1 = Remember(CreateFromGroup(
                DEMO_GROUP, "AccordionLabel", hudContent,
                "UIRefHudLine1", 0, 4, 306, 22
            ))
            state.hudLine2 = Remember(CreateFromGroup(
                DEMO_GROUP, "AccordionLabel", hudContent,
                "UIRefHudLine2", 0, 26, 306, 22
            ))
            local hudButton = Remember(UITextButton.Create(
                hudContent, "UIRefHudButton", 0, 48, 120,
                { label = Wide(hudTexts.hudButton) }
            ))
            if hudButton then
                state.hudButton = hudButton
                UITextButton.BindClick(hudButton, function() Log("hud action: reset") end)
            end
        end
    end

    local settingsTexts = TEXTS[state.language] or TEXTS.ru
    local function SettingsRow(id, kind, value, extra)
        local def = settingsTexts.settingsRows[id]
        local row = {
            id = id,
            type = kind,
            label = Wide(def.label),
            description = Wide(def.desc),
            value = value,
            placeholder = def.placeholder and Wide(def.placeholder) or nil,
        }
        if extra then
            for key, val in pairs(extra) do row[key] = val end
        end
        return row
    end
    state.settings = UISettingsForm.Create(settingsPage, "UIRefSettingsForm", 16, 16, 812, {
        saveLabel = Wide(settingsTexts.settingsSave),
        resetLabel = Wide(settingsTexts.settingsReset),
        statusSaved = Wide(settingsTexts.settingsSaved),
        statusDirty = Wide(settingsTexts.settingsDirty),
        sections = {
            {
                id = "notifications",
                title = Wide(settingsTexts.settingsSections[1].title),
                rows = {
                    SettingsRow("hints", "toggle", true),
                    SettingsRow("sound", "toggle", false),
                    SettingsRow("groupSync", "toggle", false, { disabled = true }),
                },
            },
            {
                id = "display",
                title = Wide(settingsTexts.settingsSections[2].title),
                rows = {
                    SettingsRow("compact", "toggle", false),
                    SettingsRow("profile", "input", "BossMarkers", { inputWidth = 220 }),
                    SettingsRow("delay", "input", "0.5", { inputWidth = 120 }),
                },
            },
        },
        onChange = function(id, value)
            Log("settings change: " .. tostring(id) .. "=" .. tostring(value))
        end,
        onSave = function(values)
            Log("settings save: profile=" .. tostring(values.profile)
                .. " delay=" .. tostring(values.delay)
                .. " hints=" .. tostring(values.hints))
            return true
        end,
        onReset = function()
            Log("settings reset")
        end,
    })
    if not state.settings then
        Log("settings form: create failed")
    end

    local _, screenH = GetScreenSize()
    state.tracker = UITrackerHud.Create({
        name = "UIRefTrackerHud",
        x = 24,
        y = screenH - 64,
        launcherText = "T",
        dragKey = "UIReference.TrackerHud",
        data = BuildTrackerData(state.trackerDone),
        onToggle = function(open)
            Log("tracker toggle: open=" .. tostring(open))
        end,
    })
    if not state.tracker then
        Log("tracker: create failed")
    end

    local timerPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "TimerPanel", timersPage,
        "DemoTimerPanel", 16, 16, 812, 118
    ))
    if timerPanel then
        state.timerPanel = timerPanel
        state.timerTitle = Try(function() return timerPanel:GetChildChecked("DemoTimerPanelTitle", false) end)
        state.timerHint = Try(function() return timerPanel:GetChildChecked("DemoTimerPanelHint", false) end)
        local timerTexts = TEXTS[state.language] or TEXTS.ru
        for index = 1, 5 do
            local button = Remember(UITextButton.Create(
                timerPanel, "UIRefTimerButton" .. tostring(index),
                16 + (index - 1) * 128, 64, 120,
                { label = Wide(timerTexts.timerButtons[index]) }
            ))
            if button then
                state.timerButtons[#state.timerButtons + 1] = button
                if index == 1 then
                    UITextButton.BindClick(button, function() AddTimerDemo("timerAddFlash", 8000, "danger") end)
                elseif index == 2 then
                    UITextButton.BindClick(button, function() AddTimerDemo("timerAddWave", 15000, "warning") end)
                elseif index == 3 then
                    UITextButton.BindClick(button, function() AddTimerDemo("timerAddReset", 60000, "info") end)
                elseif index == 4 then
                    UITextButton.BindClick(button, function() ToggleTimerPause() end)
                elseif index == 5 then
                    UITextButton.BindClick(button, function() ClearTimers() end)
                end
            end
        end
    end
    state.timerPaused = false
    state.timers = UITimerBars.Create(timersPage, "UIRefTimerBars", 142, 148, 560, {
        sort = true,
        tick = 100,
        urgent = 5000,
        priority = 5,
    })
    if state.timers then
        AddTimerDemo("timerPuddle", 8000, "danger", "init_puddle")
        AddTimerDemo("timerWave", 15000, "warning", "init_wave")
        AddTimerDemo("timerReset", 60000, "info", "init_reset")
    else
        Log("timerbars: create failed")
    end

    local sliderTexts = TEXTS[state.language] or TEXTS.ru
    local sliderPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderPanel", slidersPage,
        "DemoSliderPanel", 16, 16, 812, 118
    ))
    if sliderPanel then
        state.sliderPanel = sliderPanel
        state.sliderTitle = Try(function() return sliderPanel:GetChildChecked("DemoSliderPanelTitle", false) end)
        state.sliderHint = Try(function() return sliderPanel:GetChildChecked("DemoSliderPanelHint", false) end)
        local toggleButton = Remember(UITextButton.Create(
            sliderPanel, "UIRefSliderToggleDisabled", 16, 64, 220,
            { label = Wide(sliderTexts.sliderButtonToggle) }
        ))
        if toggleButton then
            state.sliderButtons[#state.sliderButtons + 1] = toggleButton
            UITextButton.BindClick(toggleButton, function() ToggleSliderDisabled() end)
        end
    end
    local sliderArea = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderArea", slidersPage,
        "DemoSliderArea", 16, 148, 812, 152
    ))
    if sliderArea then
        state.sliderDisabled = true
        state.sliders = {
            UISlider.Create(sliderArea, "UIRefSliderVolume", 24, 18, 360, {
                label = Wide(sliderTexts.sliderVolume),
                min = 0, max = 100, step = 5, value = 65, suffix = "%",
                onChange = function(root, value, pos)
                    Log("slider volume: value=" .. tostring(value) .. " pos=" .. tostring(pos))
                end,
            }),
            UISlider.Create(sliderArea, "UIRefSliderDelay", 24, 82, 360, {
                label = Wide(sliderTexts.sliderDelay),
                min = 0, max = 5, step = 0.1, value = 1.5, decimals = 1,
                suffix = Wide(sliderTexts.sliderSecondsSuffix),
                onChange = function(root, value, pos)
                    Log("slider delay: value=" .. tostring(value) .. " pos=" .. tostring(pos))
                end,
            }),
            UISlider.Create(sliderArea, "UIRefSliderQuality", 428, 18, 360, {
                label = Wide(sliderTexts.sliderQuality),
                min = 0, max = 4, step = 1, value = 3,
                onChange = function(root, value, pos)
                    Log("slider quality: value=" .. tostring(value) .. " pos=" .. tostring(pos))
                end,
            }),
            UISlider.Create(sliderArea, "UIRefSliderOpacity", 428, 82, 360, {
                label = Wide(sliderTexts.sliderOpacity),
                min = 0, max = 100, step = 10, value = 40, suffix = "%",
                disabled = true,
                onChange = function(root, value, pos)
                    Log("slider opacity: value=" .. tostring(value) .. " pos=" .. tostring(pos))
                end,
            }),
        }
    end

    local progressTexts = TEXTS[state.language] or TEXTS.ru
    local progressPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderPanel", progressPage,
        "DemoProgressPanel", 16, 16, 812, 118
    ))
    if progressPanel then
        state.progressPanel = progressPanel
        state.progressTitle = Try(function() return progressPanel:GetChildChecked("DemoSliderPanelTitle", false) end)
        state.progressHint = Try(function() return progressPanel:GetChildChecked("DemoSliderPanelHint", false) end)
        local buttonXs = { 16, 184, 352 }
        local buttonWidths = { 160, 160, 220 }
        for index = 1, 3 do
            local button = Remember(UITextButton.Create(
                progressPanel, "UIRefProgressButton" .. tostring(index),
                buttonXs[index], 64, buttonWidths[index],
                { label = Wide(progressTexts.progressButtons[index]) }
            ))
            if button then
                state.progressButtons[#state.progressButtons + 1] = button
                if index == 1 then
                    UITextButton.BindClick(button, function() RandomizeProgressDemo() end)
                elseif index == 2 then
                    UITextButton.BindClick(button, function() ResetProgressDemo() end)
                else
                    UITextButton.BindClick(button, function() ToggleProgressDisabled() end)
                end
            end
        end
    end
    local progressArea = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderArea", progressPage,
        "DemoProgressArea", 16, 148, 812, 166
    ))
    if progressArea then
        state.progressDisabled = true
        local defs = {
            { name = "UIRefProgressInfo", label = progressTexts.progressLabels[1], value = 65, status = "info", disabled = false, x = 24, y = 18 },
            { name = "UIRefProgressSuccess", label = progressTexts.progressLabels[2], value = 100, status = "success", disabled = false, x = 428, y = 18 },
            { name = "UIRefProgressWarning", label = progressTexts.progressLabels[3], value = 40, status = "warning", disabled = false, x = 24, y = 90 },
            { name = "UIRefProgressDanger", label = progressTexts.progressLabels[4], value = 18, status = "danger", disabled = true, x = 428, y = 90 },
        }
        for index, def in ipairs(defs) do
            local status = def.status
            local bar = UIProgressBar.Create(progressArea, def.name, def.x, def.y, 360, {
                label = Wide(def.label),
                min = 0, max = 100, value = def.value,
                status = status,
                disabled = def.disabled,
                animate = true,
                animateMs = 180,
                onChange = function(root, value, percent)
                    Log("progress " .. status .. ": value=" .. tostring(value) .. " percent=" .. tostring(percent))
                end,
            })
            if bar then
                state.progressBars[index] = bar
            end
        end
    end

    local dropdownTexts = TEXTS[state.language] or TEXTS.ru
    local dropdownPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "DropdownPanel", buttonsPage,
        "DemoDropdownPanel", 16, 326, 812, 112
    ))
    if dropdownPanel then
        state.dropdownPanel = dropdownPanel
        state.dropdownTitle = Try(function() return dropdownPanel:GetChildChecked("DemoDropdownPanelTitle", false) end)
        state.dropdownHint = Try(function() return dropdownPanel:GetChildChecked("DemoDropdownPanelHint", false) end)
        state.dropdownDisabled = false
        state.dropdown = UIDropdown.Create(dropdownPanel, "UIRefDropdown", 16, 64, 280, {
            items = BuildDropdownItems(),
            selectedId = "high",
            placeholder = Wide(dropdownTexts.dropdownPlaceholder),
            onChange = function(root, id, item)
                Log("dropdown selected: " .. tostring(id))
            end,
        })
        local toggleButton = Remember(UITextButton.Create(
            dropdownPanel, "UIRefDropdownToggle", 312, 64, 220,
            { label = Wide(dropdownTexts.dropdownButtonToggle) }
        ))
        if toggleButton then
            state.dropdownButton = toggleButton
            UITextButton.BindClick(toggleButton, function() ToggleDropdownDisabled() end)
        end
    end

    local tooltipTexts = TEXTS[state.language] or TEXTS.ru
    local tooltipPanel = Remember(CreateFromGroup(
        DEMO_GROUP, "TooltipPanel", tooltipsPage,
        "DemoTooltipPanel", 16, 16, 812, 118
    ))
    if tooltipPanel then
        state.tooltipPanel = tooltipPanel
        state.tooltipTitle = Try(function() return tooltipPanel:GetChildChecked("DemoTooltipPanelTitle", false) end)
        state.tooltipHint = Try(function() return tooltipPanel:GetChildChecked("DemoTooltipPanelHint", false) end)
    end
    local tooltipCard = Remember(CreateFromGroup(
        DEMO_GROUP, "SliderArea", tooltipsPage,
        "DemoTooltipArea", 16, 148, 812, 152
    ))
    if tooltipCard then
        state.tooltipLabelHelp = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", tooltipCard,
            "UIRefTooltipLabelHelp", 24, 20, 420, 22
        ))
        state.tooltipHelpShort = UITooltip.CreateHelp(tooltipCard, "UIRefTooltipHelpShort", 24, 50, {
            title = Wide(tooltipTexts.tooltipShortTitle),
            message = Wide(tooltipTexts.tooltipShortMessage),
            side = "top",
            delay = 350,
        })
        state.tooltipHelpLong = UITooltip.CreateHelp(tooltipCard, "UIRefTooltipHelpLong", 56, 50, {
            title = Wide(tooltipTexts.tooltipLongTitle),
            message = Wide(tooltipTexts.tooltipLongMessage),
            side = "top",
            delay = 350,
        })
        state.tooltipLabelZone = Remember(CreateFromGroup(
            DEMO_GROUP, "AccordionLabel", tooltipCard,
            "UIRefTooltipLabelZone", 24, 86, 420, 22
        ))
        state.tooltipHotButton = Remember(UITextButton.Create(tooltipCard, "UIRefTooltipHotButton", 24, 112, 220, {
            label = Wide(tooltipTexts.tooltipZoneButton),
            disabled = true,
        }))
        state.tooltipArea = UITooltip.CreateArea(tooltipCard, "UIRefTooltipArea", 16, 106, 260, 44, {
            title = Wide(tooltipTexts.tooltipZoneTitle),
            message = Wide(tooltipTexts.tooltipZoneMessage),
            side = "top",
            delay = 350,
        })
    end

    local menuItems = {}
    for index = 1, 12 do
        menuItems[index] = {
            id = tostring(index),
            text = tostring(index),
            active = index == 1 or index == 5 or index == 9,
            onClick = function(item, active)
                Log("quick item " .. tostring(item.id) .. " active=" .. tostring(active))
            end,
        }
    end
    state.menu = UIQuickMenu.Create({
        name = "UIRefQuickMenu",
        dragKey = "UIReference.QuickButton",
        items = menuItems,
        actions = {
            {
                width = 117,
                onClick = function()
                    Log("quick action: save")
                end,
            },
            {
                width = 117,
                onClick = function()
                    Log("quick action: share")
                end,
            },
            {
                width = 40,
                label = "...",
                onClick = function(menu)
                    UIQuickMenu.Close(menu)
                    if state.window then
                        UIWindow.Show(state.window)
                        UpdateLauncherState()
                    end
                end,
            },
        },
    })
    if not state.menu then
        Log("quick menu: create failed")
    end

    UpdateTexts()
    UpdateLauncherState()
    return true
end

local Init

local function ScheduleRetry()
    if state.retryToken ~= nil then return end
    local token = {}
    state.retryToken = token
    local ok = pcall(common.DelayedCall, 500, function()
        if state.retryToken ~= token then return end
        state.retryToken = nil
        Init()
    end)
    if not ok then state.retryToken = nil end
end

Init = function()
    local form = GetForm()
    if not form then
        ScheduleRetry()
        return
    end
    state.retryToken = nil
    if BuildDemo() then
        Log("demo initialized")
    else
        ScheduleRetry()
    end
end

local function OnUiReloaded()
    state.retryToken = nil
    Init()
end

pcall(common.RegisterEventHandler, OnUiReloaded, "EVENT_UI_RELOADED")

Init()
