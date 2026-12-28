# QuickMenu

Быстрое меню в стиле BossMarkersV1: плавающая кнопка-лончер `M`, рядом с ней всплывает панель с сеткой слотов 40×40 и нижним рядом кнопок действий.

![preview](preview.png)

## Размеры и состав

Для сетки 6×3:

- панель **322×208**;
- сетка: 6 колонок × 3 строки, слот **40×40**, шаг 10;
- отступы: слева/справа 16, сверху/снизу 14;
- ряд действий: высота 30, отступ от сетки 10, зазор между кнопками 8;
- лончер: **32×32**, округлый фон `UiButtonNormal` / `UiButtonHoverMuted` / `UiButtonPressed`, буква `M` отдельным текстовым слоем (`AllodsSystem` 15 px, `0xff9fdcff`).

Размер панели считается от `columns` и `rows`; `rows` по умолчанию = `ceil(количество items / columns)`.

| Элемент | Вид |
|---|---|
| Слот обычный | `QuickSlotNormal`: полупрозрачная светлая подложка `0x12ffffff` |
| Слот под курсором | `QuickSlotHover`: `0x33ffffff` |
| Слот нажатый | `QuickSlotPressed`: `0x55ffffff` |
| Слот активный | четыре белые полосы 2 px по краям (`QuickMenuItemEdge*`) |
| Текст слота | `AllodsSystem` 18 px, `0xffd6f4ff`, по центру |
| Кнопки действий | фон `UiButton*` из BossMarkersV1, текст 13 px по центру, высота 30 |

В BossMarkersV1 обычный слот полностью прозрачен, потому что внутри рисуется превью метки. В универсальном шаблоне оставлена слабая подложка, чтобы слоты с цифрой/текстом не «висели» на пустом фоне. Если нужны только превью-метки, верните `QuickSlotNormal` цвет `0x00ffffff`.

## Поведение

- Клик по лончеру открывает/закрывает меню; после перетаскивания клик подавляется через `DnD.JustDropped`.
- Меню позиционируется рядом с кнопкой: справа, если кнопка в левой половине экрана, и слева, если в правой; координаты прижимаются к краям с отступом 8 px.
- При перетаскивании лончера открытое меню следует за ним: helper добавляет свой обработчик в `DnD.OnLayoutChanged` и подписан на `EVENT_POS_CONVERTER_CHANGED`.
- Клик по слоту переключает его активность (белые края) и вызывает `item.onClick(item, active, menu)`.
- Клик по кнопке действия вызывает `action.onClick(menu, action)`. Меню само не закрывается — это решает callback.
- Язык и подписи действий задаёт аддон через `SetActionLabel` / `SetItemText`.

## Зависимости

- **LibDnD** — глобальная таблица `DnD` для перетаскивания лончера. Копируется один раз на аддон (в витрине — `UIReference/Scripts/LibDnD.lua`).
- Без LibDnD меню и клики работают, но лончер не перетаскивается.

## Состав модуля

```text
Modules/QuickMenu/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── QuickSlotNormal.(WidgetLayerSimpleTexture).xdb
│   ├── QuickSlotHover.(WidgetLayerSimpleTexture).xdb
│   ├── QuickSlotPressed.(WidgetLayerSimpleTexture).xdb
│   ├── QuickWhite.(WidgetLayerSimpleTexture).xdb
│   ├── UiPanelBg.*
│   └── UiButton*.*
└── Widgets/
    ├── QuickMenuToggle.(WidgetButton).xdb
    ├── QuickMenuToggleText.(WidgetTextView).xdb
    ├── QuickMenuPanel.(WidgetPanel).xdb
    ├── QuickMenuItem.(WidgetButton).xdb
    ├── QuickMenuItemText.(WidgetTextView).xdb
    ├── QuickMenuItemEdgeTop/Bottom/Left/Right.(WidgetPanel).xdb
    ├── QuickMenuAction.(WidgetButton).xdb
    ├── QuickMenuActionText.(WidgetTextView).xdb
    ├── QuickMenuTemplates.(UIRelatedWidgets).xdb
    ├── QuickMenuItemTextFormat.txt
    ├── QuickMenuToggleTextFormat.txt
    └── QuickMenuActionTextFormat.txt
```

## Как подключить

1. Скопировать `Modules/QuickMenu` в аддон, подключить `Scripts/example.lua` после `LibDnD.lua`.
2. Зарегистрировать группу шаблонов:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefQuickMenu</groupName>
        <widgets href="Modules/QuickMenu/Widgets/QuickMenuTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать меню:

```lua
local menu = UIQuickMenu.Create({
    dragKey = "MyAddon.QuickButton", -- уникальный ключ для каждого меню
    -- x = 1552, y = 434,           -- необязательно; по умолчанию справа по центру
    items = {
        { id = "1", text = "1", active = true, onClick = function(item, active)
            -- ...
        end },
        -- ... до 12 слотов для 6x3
    },
    actions = {
        { label = "Save",  width = 117, onClick = function(menu) end },
        { label = "Share", width = 117, onClick = function(menu) end },
        { label = "...",   width = 40,  onClick = function(menu) UIQuickMenu.Close(menu) end },
    },
})

UIQuickMenu.SetItemActive(menu, "1", false)
UIQuickMenu.SetActionLabel(menu, 1, "Сохранить")
UIQuickMenu.Open(menu) / Close(menu) / Toggle(menu)
UIQuickMenu.Destroy(menu)
```

`SetActionLabel` и `SetItemText` принимают `WString` или строку в системной кодировке; для UTF-8 используйте `Wide(...)` аддона.

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIQuickMenu.Create(opts)` | Создать лончер и скрытую панель. `opts`: `items`, `actions`, `columns`, `rows`, `x`, `y`, `dragKey`, `name`, `toggleLabel` (по умолчанию `M`), `launcherPriority`, `panelPriority`, `onOpen`, `onClose` |
| `UIQuickMenu.Open / Close / Toggle / IsOpen` | Управление панелью |
| `UIQuickMenu.SetItemActive(menu, id, active)` | Включить/выключить белые края слота |
| `UIQuickMenu.IsItemActive(menu, id)` | Текущее состояние слота |
| `UIQuickMenu.SetItemText(menu, id, text)` | Заменить подпись слота |
| `UIQuickMenu.SetActionLabel(menu, index, label)` | Заменить подпись кнопки действия |
| `UIQuickMenu.GetLauncher(menu)` | Доступ к виджету лончера |
| `UIQuickMenu.Destroy(menu)` | Снять DnD, удалить панель и лончер |

## Что заменить при копировании

- **Реакции:** `ui_quick_menu_toggle`, `ui_quick_menu_item`, `ui_quick_menu_action` — лучше добавить префикс аддона.
- **Группу шаблонов:** `UIRefQuickMenu`.
- **Ключ перетаскивания:** `dragKey`; если меню несколько — у каждого свой.
- **Вид слотов:** сейчас внутри слота цифра/текст. Для иконок и превью меток добавьте своих детей в `QuickMenuItem` (или замените `QuickMenuItemText`) — слот остаётся кнопкой 40×40.

## Ограничения

- Закрытие по клику вне меню и по Esc не встроено — вызывайте `UIQuickMenu.Close` из действия или из своего обработчика.
- Список слотов фиксируется при создании; меняются активность, текст и подписи действий.
- Активность слотов хранится в helper и не сохраняется в конфиг; синхронизация с данными аддона — через `SetItemActive`.
- После клика по слоту или действию меню остаётся открытым.
- Ресайз панели не предусмотрен: размер определяется сеткой и рядом действий.
