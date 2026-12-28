# ContextMenu

Всплывающее меню действий в стиле BossMarkersV1: панель `UiPanelBg` со строками 30 px, плоской hover-подсветкой, серыми disabled-строками и автопозиционированием у края экрана.

![preview](preview.png)

## Размеры и устройство

- Ширина по умолчанию **190 px**, задаётся через `opts.width` (минимум 120).
- Строка: высота **30 px**, зазор 2 px, отступы панели 8 px.
- Высота панели = `8·2 + N·30 + (N−1)·2` (для 6 строк — 206 px).
- Текст строки: слева, отступ 12 px, `AllodsSystem` 13 px; обычный — `0xffe8f6ff`, disabled — `0xff7c8b98`.
- Фон строки: прозрачный `MenuItemIdle`, hover `MenuItemHover` `0x1fffffff`, нажатие `MenuItemPressed` `0x30ffffff`.
- Панель: `ContextMenuPanel` с фоном `UiPanelBg`, `PickChildrenOnly=true`, приоритет по умолчанию 900.

## Позиционирование

- `UIContextMenu.Open(items, x, y, opts)` — абсолютные виртуальные координаты.
- `UIContextMenu.OpenAt(items, anchorWidget, opts)` — берёт `GetRealRect()` якоря и переводит в виртуальные координаты; ставит меню справа от якоря (`+4 px`), если не помещается — слева; затем прижимает к экрану с отступом 8 px.
- Открыто может быть только одно меню: новый `Open` закрывает предыдущее.

## Поведение

- Клик по доступной строке закрывает меню и вызывает `item.onClick(item, menu)`.
- Disabled-строки не реагируют на клик и показывают серый текст.
- Клик вне меню и Esc не закрывают меню (как в BossMarkersV1); закрытие — по выбору пункта или через `UIContextMenu.Close`.

## Состав модуля

```text
Modules/ContextMenu/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── MenuItemIdle.(WidgetLayerSimpleTexture).xdb
│   ├── MenuItemHover.(WidgetLayerSimpleTexture).xdb
│   └── MenuItemPressed.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── ContextMenuPanel.(WidgetPanel).xdb
    ├── ContextMenuRow.(WidgetButton).xdb
    ├── ContextMenuRowText.(WidgetTextView).xdb
    ├── ContextMenuRowTextDisabled.(WidgetTextView).xdb
    ├── ContextMenuTemplates.(UIRelatedWidgets).xdb
    ├── ContextMenuRowTextFormat.txt
    └── ContextMenuRowTextDisabledFormat.txt
```

## Как подключить

1. Скопировать `Modules/ContextMenu`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefContextMenu</groupName>
        <widgets href="Modules/ContextMenu/Widgets/ContextMenuTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Открыть меню:

```lua
UIContextMenu.OpenAt({
    { id = "open",   label = Wide("Открыть"),       onClick = function(item) end },
    { id = "rename", label = Wide("Переименовать"), onClick = function(item) end },
    { id = "share",  label = Wide("Поделиться"),    onClick = function(item) end },
    { id = "delete", label = Wide("Удалить"),       onClick = function(item) end },
    { id = "nope",   label = Wide("Недоступно"),    disabled = true },
    { id = "cancel", label = Wide("Отмена"),        onClick = function(item) end },
}, buttonWidget, { width = 190 })
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIContextMenu.Open(items, x, y, opts)` | Открыть меню в абсолютных координатах; `opts`: `width`, `priority`, `name` |
| `UIContextMenu.OpenAt(items, anchorWidget, opts)` | Открыть рядом с виджетом (справа/слева) |
| `UIContextMenu.Close(menu)` | Закрыть меню (или текущее, если `menu` не передан) |
| `UIContextMenu.IsOpen(menu)` | Открыто ли меню |
| `UIContextMenu.GetSize(items, opts)` | `width, height` для списка пунктов |

Пункт: `{ id, label, onClick, disabled }`; `separator = true` пока игнорируется.

## Что заменить при копировании

- **Группу:** `UIRefContextMenu`.
- **Реакцию:** `ui_context_menu_item`.
- **Ширину и цвета:** `opts.width`; слои `MenuItemIdle/Hover/Pressed`.

## Ограничения

- Нет разделителей и подменю.
- Нет закрытия по клику вне меню и по Esc.
- Нет иконок и горячих клавиш в строках.
- Позиция пересчитывается только при открытии; при движении якоря открытое меню не следует за ним.
