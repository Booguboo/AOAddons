# Hud

Компактная перетаскиваемая HUD-панель в стиле FarmTracker / BossMarkersV1: полупрозрачный корпус, плоская шапка 36 px с шевроном, тело с произвольным содержимым, сворачивание до полосы 46 px.

![preview](preview.png)

## Размеры и устройство

- Корпус панели полупрозрачный: `HudPanelBg` (девятисрезовая `UiPanelBg`) с тонировкой `0x99ffffff` — около 60% непрозрачности, сквозь тело и шапку просвечивает игровой мир.
- Ширина по умолчанию **330 px**, высота зависит от состояния и `bodyHeight`.
- Шапка: `x = 4`, `y = 4`, ширина `width - 8`, высота **36 px**, фон `HudHeaderBg` `0xe61b232d` (плоская полоса).
- Заголовок: `x = 14`, `y = 8`, `AllodsSystem` 14 px, `0xffd6f4ff`.
- Кнопка сворачивания: **32×32** в правом краю полосы (`x = width - 36`, `y = 6`), без подложки в обычном состоянии; hover `0x1fffffff`, нажатие `0x30ffffff`.
- Иконка: 16×16 chevron — вниз (`ChevronDownNormal`) в раскрытом состоянии, вправо (`ChevronRightNormal`) в свёрнутом.
- Тело (`HudContent`): `x = 12`, `y = 44`, ширина `width - 24`, высота `bodyHeight` (по умолчанию 86).
- Высота раскрытой панели: `44 + bodyHeight + 10`; свёрнутой: **46 px**.

## Поведение

- Панель перетаскивается за шапку через `LibDnD`; позиция сохраняется по ключу `dragKey`.
- Клик по шеврону сворачивает/разворачивает панель: тело скрывается, высота панели меняется, иконка меняется на противоположную; вызывается `onToggle(collapsed, hudWidget)`.
- `SetCollapsed(hud, collapsed, silent)` и `ToggleCollapsed(hud, silent)` меняют состояние; `silent = true` — без callback.
- `GetContent(hud)` возвращает панель тела для добавления любых дочерних виджетов (координаты относительны тела).
- `SetTitle`, `Show`, `Hide`, `IsVisible`, `IsCollapsed`, `Refresh`, `Destroy`.
- При сворачивании/разворачивании текущая позиция читается из размещения root, поэтому панель не прыгает после перетаскивания.
- Сохранение состояния «свёрнута» в конфиг — на стороне потребителя (в `onToggle`).

## Зависимости

- **LibDnD** — глобальная таблица `DnD` для перетаскивания (копируется один раз на аддон).

## Состав модуля

```text
Modules/Hud/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── HudPanelBg.(WidgetLayerTiledTexture).xdb
│   ├── HudHeaderBg.(WidgetLayerSimpleTexture).xdb
│   ├── HudToggleIdle/Hover/Pressed.(WidgetLayerSimpleTexture).xdb
│   ├── ChevronDownNormal.*
│   └── ChevronRightNormal.*
└── Widgets/
    ├── HudPanel.(WidgetPanel).xdb
    ├── HudHeader.(WidgetPanel).xdb
    ├── HudTitle.(WidgetTextView).xdb
    ├── HudToggleButton.(WidgetButton).xdb
    ├── HudToggleExpandIcon.(WidgetPanel).xdb
    ├── HudToggleCollapseIcon.(WidgetPanel).xdb
    ├── HudContent.(WidgetPanel).xdb
    ├── HudTemplates.(UIRelatedWidgets).xdb
    └── HudTitleFormat.txt
```

## Как подключить

1. Убедиться, что `LibDnD.lua` подключён раньше helper-скрипта.
2. Скопировать `Modules/Hud`, подключить `Scripts/example.lua`.
3. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefHud</groupName>
        <widgets href="Modules/Hud/Widgets/HudTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

4. Создать и наполнить:

```lua
local hud = UIHud.Create(nil, "MyHud", 24, 96, 330, {
    title = Wide("Сводка"),
    bodyHeight = 86,
    dragKey = "MyAddon.Hud",
    onToggle = function(collapsed)
        -- сохранить collapsed в конфиг
    end,
})
local content = UIHud.GetContent(hud)
-- добавить в content тексты, кнопки и т.п.
UIHud.SetCollapsed(hud, true)
UIHud.SetTitle(hud, Wide("Новый заголовок"))
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIHud.Create(parent, name, x, y, width, opts)` | Создать панель. `opts`: `title`, `bodyHeight`, `collapsed`, `dragKey`, `priority`, `onToggle` |
| `UIHud.GetContent(hud)` | Панель содержимого |
| `UIHud.SetCollapsed(hud, collapsed, silent)` | Свернуть/развернуть |
| `UIHud.ToggleCollapsed(hud, silent)` | Переключить |
| `UIHud.IsCollapsed(hud)` | Состояние |
| `UIHud.SetTitle(hud, title)` | Заголовок |
| `UIHud.Show / Hide / IsVisible` | Видимость |
| `UIHud.Refresh(hud)` | Пересчитать раскладку |
| `UIHud.Destroy(hud)` | Снять DnD и удалить панель |

## Что заменить при копировании

- **Группу:** `UIRefHud`.
- **Реакцию:** `ui_hud_toggle_click`.
- **`dragKey`:** уникальный для каждого HUD; иначе позиции разных панелей перезапишут друг друга.
- **Сохранение состояния:** модуль не пишет `collapsed` в конфиг, это делает `onToggle`.

## Ограничения

- Нет изменения ширины/высоты тела на лету (кроме свёрнутого состояния) и ресайза мышью.
- Нет автоматического скрытия без аватара — вызывайте `Hide/Show` по событиям аддона.
- Нет кнопки закрытия в шапке; только сворачивание.
- При изменении `width` после создания заголовок и кнопка не пересчитываются — пересоздайте панель.
