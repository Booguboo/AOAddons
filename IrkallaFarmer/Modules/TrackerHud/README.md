# TrackerHud

Компактный трекер в духе `IrkallaFarmer`: кнопка-лончер **32×32** у края экрана, раскрывающаяся рядом панель **380×168** с заголовком, балансом, событием, ежедневной/еженедельной строками, прогресс-баром и строкой следующего сброса, а также текст-напоминание **320×32** рядом с кнопкой, когда панель свёрнута (например, «Событие через 15 мин»).

![preview](preview.png)

## Зависимости

- **LibDnD** (глобальная таблица `DnD`) — перетаскивание кнопки-лончера и сохранение её позиции по `dragKey`. Без `LibDnD` модуль работает, но кнопка не перетаскивается.

Других модулей не требует.

## Размеры и устройство

- Кнопка-лончер: **32×32**, фон `UiButtonNormal` / `UiButtonHover` / `UiButtonPressed`, в открытом состоянии — вариант `UiButtonSelected`; текст по умолчанию `T` (`launcherText`). Через `opts.icon` или `SetIcon` вместо текста можно показать иконку (`TrackerButtonIcon` 20×20 по центру).
- Панель: **380×168**, полупрозрачный фон `TrackerPanelBg` (`UiPanelBg` с тонировкой `0x99ffffff`).
- Позиционирование панели: открывается справа от кнопки, если кнопка в левой половине экрана, и слева — если в правой; по вертикали центрируется относительно кнопки и прижимается к границам экрана с отступом **8 px**. При перетаскивании кнопки и смене разрешения панель пересчитывается.
- Напоминание рядом с кнопкой: капсула **320×32** (`opts.reminderWidth`), фон `TrackerPanelBg` (`UiPanelBg` с тонировкой `0x99ffffff`), слева цветной акцент **3×16** (`x = 10`, `y = 8`), текст `AllodsSystem` 14 px с обводкой, выровнен по левому краю (`x = 22`). Показывается только при **закрытой** панели, если текст напоминания не пустой; располагается с той же стороны от кнопки, где откроется панель (зазор 8 px), выравнивается по высоте кнопки (32 px) и прижимается к границам экрана. При открытии панели скрывается, при закрытии возвращается; при перетаскивании кнопки следует за ней.
  - Цвета акцента и текста (`reminderState`): `soon` — `0xffffe08a` (янтарный, по умолчанию), `active` — `0xff8fe08a` (зелёный), `info` — `0xff58c8ea` (голубой), `bad` — `0xffff8a7a` (красный).
- Внутренние элементы панели:
  - заголовок: `x = 14`, `y = 8`, `206×24`, `AllodsSystem` 18 px, `0xffd6f4ff`;
  - баланс: `x = 222`, `y = 8`, `144×24`, 16 px, `0xffffdc7a`, по правому краю;
  - строка события: `x = 14`, `y = 34`, `352×22`, 14 px, `0xffe8f6ff`;
  - разделитель: `y = 62`, `352×1`, `0x22ffffff`;
  - ежедневная строка: `y = 70`, подпись `220×22`, статус `124×22` справа; выполненная строка перечёркивается линией `220×2` цвета `0xffd6e4f0`;
  - еженедельная строка: `y = 98`, те же колонки;
  - прогресс-бар: `x = 14`, `y = 126`, `352×4`; фон `0x33ffffff`, заполнение `0xff58c8ea`, ширина = `progress × 352`;
  - следующая строка: `y = 140`, `352×20`, 12 px, `0xffa9bbd0`.
- У всего текста обводка `outline="1" outlinecolor="0xff05080c"`.
- Цвета статусов (`dailyState` / `weeklyState`):
  - `done` — `0xff8fe08a` (зелёный);
  - `todo` — `0xffa9bbd0` (приглушённый);
  - `warn` — `0xffffdc7a` (янтарный);
  - `bad` — `0xffff8a7a` (красный).

## Поведение

- `UITrackerHud.Create(opts)` создаёт кнопку и скрытую панель, возвращает handle для API.
- Клик по кнопке открывает/закрывает панель и переключает её вариант на `selected`; вызывается `onToggle(open, handle)`.
- Кнопку можно перетаскивать через `LibDnD`; при отпускании/изменении раскладки открытая панель следует за ней.
- `dailyState = "done"` автоматически включает перечёркивание, если `dailyStrike` не передан явно; `SetDaily(..., "done")` делает то же самое.
- `weeklyProgress` принимает число от `0` до `1`, обрезается по границам; при `0` заполнение скрыто.
- `SetData` объединяет переданные поля с текущими данными; `GetData` возвращает копию (текстовые поля — `WString`).
- `reminder` / `reminderState` можно задать через `data` или `SetData`, а также отдельно через `SetReminder(handle, text, state)`; пустой `reminder` скрывает плашку.
- Язык/тексты меняются через повторный `SetData` или отдельные сеттеры.

## Состав модуля

```text
Modules/TrackerHud/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── TrackerPanelBg.(WidgetLayerTiledTexture).xdb
│   ├── TrackerIconLayer.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerDividerBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerStrikeBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerProgressTrackBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerProgressFillBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerReminderAccentSoonBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerReminderAccentActiveBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerReminderAccentInfoBg.(WidgetLayerSimpleTexture).xdb
│   ├── TrackerReminderAccentBadBg.(WidgetLayerSimpleTexture).xdb
│   ├── UiButtonNormal.*
│   ├── UiButtonHover.*
│   ├── UiButtonPressed.*
│   └── UiButtonSelected.*
└── Widgets/
    ├── TrackerButton.(WidgetButton).xdb
    ├── TrackerButtonIcon.(WidgetPanel).xdb
    ├── TrackerButtonText.(WidgetTextView).xdb
    ├── TrackerPanel.(WidgetPanel).xdb
    ├── TrackerDivider.(WidgetPanel).xdb
    ├── TrackerStrike.(WidgetPanel).xdb
    ├── TrackerProgressTrack.(WidgetPanel).xdb
    ├── TrackerProgressFill.(WidgetPanel).xdb
    ├── TrackerTitle.(WidgetTextView).xdb
    ├── TrackerBalance.(WidgetTextView).xdb
    ├── TrackerEvent.(WidgetTextView).xdb
    ├── TrackerRowLabel.(WidgetTextView).xdb
    ├── TrackerRowStatus.(WidgetTextView).xdb
    ├── TrackerNextRun.(WidgetTextView).xdb
    ├── TrackerReminder.(WidgetPanel).xdb
    ├── TrackerReminderText.(WidgetTextView).xdb
    ├── TrackerReminderAccentSoon.(WidgetPanel).xdb
    ├── TrackerReminderAccentActive.(WidgetPanel).xdb
    ├── TrackerReminderAccentInfo.(WidgetPanel).xdb
    ├── TrackerReminderAccentBad.(WidgetPanel).xdb
    ├── TrackerTemplates.(UIRelatedWidgets).xdb
    ├── TrackerButtonTextFormat.txt
    ├── TrackerTitleFormat.txt
    ├── TrackerBalanceFormat.txt
    ├── TrackerEventFormat.txt
    ├── TrackerLabelFormat.txt
    ├── TrackerStatusFormat.txt
    ├── TrackerNextRunFormat.txt
    └── TrackerReminderTextFormat.txt
```

## Как подключить

1. Убедиться, что `LibDnD.lua` подключён раньше helper-скрипта (для перетаскивания).
2. Скопировать `Modules/TrackerHud`, подключить `Scripts/example.lua`.
3. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>IrkallaFarmerTrackerHud</groupName>
        <widgets href="Modules/TrackerHud/Widgets/TrackerTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

4. Создать трекер и наполнить данными:

```lua
local tracker = UITrackerHud.Create({
    name = "MyTracker",
    x = 32, y = 190,
    launcherText = "T",
    dragKey = "MyAddon.TrackerHud",
    data = {
        title = Wide("Иркалла"),
        balance = Wide("12 345"),
        event = Wide("Событие: Пылающая бездна"),
        dailyLabel = Wide("Ежедневные задания"),
        dailyText = Wide("Не выполнено"),
        dailyState = "todo",       -- done | todo | warn | bad
        weeklyLabel = Wide("Недельные задания"),
        weeklyText = Wide("3 / 7"),
        weeklyProgress = 3 / 7,    -- 0..1
        weeklyState = "warn",
        nextRun = Wide("Сброс через 2 ч 15 мин"),
        reminder = Wide("Событие через 15 мин"),
        reminderState = "soon",    -- soon | active | info | bad
    },
    reminderWidth = 320,
    onToggle = function(open, handle) end,
})

UITrackerHud.SetDaily(tracker, Wide("Ежедневные задания"), Wide("Выполнено"), "done")
UITrackerHud.SetWeekly(tracker, Wide("Недельные задания"), Wide("7 / 7"), 1, "done")
UITrackerHud.SetReminder(tracker, Wide("Событие уже идёт"), "active")
UITrackerHud.Toggle(tracker)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UITrackerHud.Create(opts)` | Создать кнопку и панель; возвращает handle |
| `UITrackerHud.SetData(handle, data)` | Обновить поля данных (объединение с текущими) |
| `UITrackerHud.GetData(handle)` | Копия текущих данных |
| `UITrackerHud.SetTitle / SetBalance / SetEvent / SetNextRun` | Обновить одно текстовое поле |
| `UITrackerHud.SetDaily(handle, label, text, state, strike)` | Обновить ежедневную строку |
| `UITrackerHud.SetWeekly(handle, label, text, progress, state, strike)` | Обновить еженедельную строку и прогресс |
| `UITrackerHud.SetReminder(handle, text, state)` | Задать текст и цвет напоминания рядом с кнопкой |
| `UITrackerHud.SetLauncherText(handle, text)` | Текст/символ на кнопке-лончере |
| `UITrackerHud.SetIcon(handle, texture)` | Иконка на кнопке-лончере (`nil` возвращает текст) |
| `UITrackerHud.SetVisible(handle, visible)` | Показать или скрыть кнопку, панель и напоминание |
| `UITrackerHud.Toggle / Open / Close / IsOpen` | Управление панелью |
| `UITrackerHud.RefreshLayout(handle)` | Пересчитать позицию панели у кнопки |
| `UITrackerHud.Destroy(handle)` | Снять DnD и удалить кнопку и панель |

`opts` для `Create`: `name`, `x`, `y`, `launcherText`, `icon`, `dragKey`, `data`, `open`, `reminderWidth`, `buttonPriority`, `panelPriority`, `onToggle`.

Поля `data`: `title`, `balance`, `event`, `dailyLabel`, `dailyText`, `dailyState`, `dailyStrike`, `weeklyLabel`, `weeklyText`, `weeklyProgress`, `weeklyState`, `weeklyStrike`, `nextRun`, `reminder`, `reminderState`.

## Что заменить при копировании

- **Группу:** `IrkallaFarmerTrackerHud`.
- **Реакцию кнопки:** `IrkallaFarmerToggle`.
- **`dragKey`:** уникальный для каждого трекера.
- **Тексты/локализацию:** передавать через `data` и сеттеры; значения по умолчанию в helper-скрипте английские.
- **Иконку на кнопке:** передавать текстуру в `opts.icon` или `UITrackerHud.SetIcon(handle, texture)`; текст остаётся запасным вариантом.

## Ограничения

- Панель фиксированного размера 380×168; нет прокрутки и изменения ширины/высоты через API.
- Нет автоматического источника данных и таймеров — значения передаёт вызывающий код.
- Нет закрытия по клику вне панели/Esc; закрытие — повторным кликом по кнопке или через `Close`.
- Размеры/позиции внутренних элементов заданы константами в helper-скрипте и шаблонах.
- Нет иконок у строк, звуков и анимаций; прогресс-бар всегда одного цвета (`0xff58c8ea`).
- Напоминание — одна строка без переноса; длинный текст обрезается по ширине капсулы (`reminderWidth`, по умолчанию 320).
- Позиция кнопки сохраняется через `LibDnD`; без `LibDnD` перетаскивание недоступно.
