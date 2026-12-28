# Tooltip

Всплывающая подсказка в стиле витрины: hover-триггер в виде иконки «?» **20×20** или прозрачной зоны, popup-панель шириной **280 px** с заголовком и многострочным текстом, задержкой показа, выбором стороны и переворотом у края экрана.

![preview](preview.png)

## Размеры и устройство

- Popup: ширина **280 px** по умолчанию (минимум 180), фон `UiPanelBg`, приоритет **950** (выше `ContextMenu` и `Dropdown`), `TransparentInput = true` — не перехватывает мышь.
- Триггеры («?» и зона наведения) имеют приоритет **500** — выше обычных кнопок и полей, поэтому зона не перекрывается контролами под ней.
- Заголовок: `AllodsSystem` 14 px, `0xffd6f4ff`, слева (`x = 12`, `y = 8`, высота 20), с обводкой `0x05080c`.
- Сообщение: `AllodsSystem` 12 px, `0xffc8d8e6`, слева (`x = 12`, `y = 30` или `8` без заголовка), многострочное с переносом, с обводкой.
- Высота рассчитывается автоматически:
  - только заголовок — 36 px;
  - сообщение — `lines × 16 px` (минимум 18 px), строки оцениваются как `innerWidth / 6.4` символов;
  - итог: `yСообщения + высотаСообщения + 8 px`.
  - можно передать точное `height`.
- Кнопка-справка «?»: **20×20**, фон `TooltipHelpIdle` `0x14ffffff`, hover `0x26ffffff`, нажатие `0x38ffffff`, глиф `?` 13 px `0xff9fdcff` с обводкой.
- Прозрачная зона: `TooltipArea` — кнопка задаваемого размера (по умолчанию 32×32) с прозрачным фоном и `reactionOnPointing`.

## Поведение

- Оба триггера используют `reactionOnPointing` с реакцией `ui_tooltip_pointing`.
- При наведении (`active = true`) показ планируется через `delay` (по умолчанию **350 мс** для триггеров; у `Show` — 0); при уходе (`active = false`) отложенный показ отменяется, а открытая подсказка этого триггера закрывается.
- Одновременно показывается только одна подсказка; наведение на другой триггер закрывает предыдущую.
- Позиционирование относительно `anchor` (по умолчанию сам триггер):
  - `side = "top"` (по умолчанию) — над якорем, по центру;
  - `side = "bottom"` — под якорем; если не помещается — переворачивается вверх;
  - `side = "left"` / `"right"` — сбоку по центру; если не помещается — переворачивается на другую сторону;
  - отступ `offset = 8 px`, затем координаты прижимаются к краям экрана с отступом 8 px.
- `UITooltip.Show(opts)` — показать вручную (`anchor` или `rect` или `x,y`; `delay` по умолчанию 0).
- `UITooltip.Hide()` — скрыть активную подсказку и отменить отложенный показ.
- `UITooltip.SetContent(handle, opts)` — обновить тексты/параметры триггера (например, при смене языка); если подсказка этого триггера открыта, она пересоздаётся с новым содержимым.

## Состав модуля

```text
Modules/Tooltip/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── TooltipHelpIdle/Hover/Pressed.(WidgetLayerSimpleTexture).xdb
│   └── TooltipAreaIdle.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── TooltipPopup.(WidgetPanel).xdb
    ├── TooltipTitle.(WidgetTextView).xdb
    ├── TooltipMessage.(WidgetTextView).xdb
    ├── TooltipHelpGlyph.(WidgetTextView).xdb
    ├── TooltipHelp.(WidgetButton).xdb
    ├── TooltipArea.(WidgetButton).xdb
    ├── TooltipTemplates.(UIRelatedWidgets).xdb
    ├── TooltipTitleFormat.txt
    ├── TooltipMessageFormat.txt
    └── TooltipHelpGlyphFormat.txt
```

## Как подключить

1. Скопировать `Modules/Tooltip`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefTooltip</groupName>
        <widgets href="Modules/Tooltip/Widgets/TooltipTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать триггеры:

```lua
local help = UITooltip.CreateHelp(parent, "HelpButton", 24, 24, {
    title = Wide("Подсказка"),
    message = Wide("Короткий текст подсказки."),
    side = "top",
    delay = 350,
})

local area = UITooltip.CreateArea(parent, "HoverArea", 24, 80, 220, 40, {
    title = Wide("Зона"),
    message = Wide("Наведите курсор на зону."),
    side = "bottom",
})

UITooltip.SetContent(help, {
    title = Wide("Новое имя"),
    message = Wide("Новый текст."),
})

UITooltip.Show({ anchor = someWidget, title = Wide("..."), message = Wide("...") })
UITooltip.Hide()
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UITooltip.CreateHelp(parent, name, x, y, opts)` | Создать кнопку «?» 20×20; возвращает виджет-триггер |
| `UITooltip.CreateArea(parent, name, x, y, width, height, opts)` | Создать прозрачную hover-зону |
| `UITooltip.SetContent(handle, opts)` | Обновить `title`, `message`, `glyph`, `side`, `delay`, `width` и др. |
| `UITooltip.Show(opts)` | Показать подсказку вручную |
| `UITooltip.Hide()` | Скрыть и отменить отложенный показ |
| `UITooltip.IsVisible()` | Открыта ли подсказка сейчас |
| `UITooltip.Destroy(handle)` | Удалить триггер (и скрыть его подсказку) |

`opts`: `title`, `message`, `side` (`top`/`bottom`/`left`/`right`), `offset` (8), `delay` (у триггеров 350 мс), `width` (280), `height`, `glyph` (для `CreateHelp`), `anchor`, `rect`, `x`, `y`, `name`, `priority` (у триггеров по умолчанию 500).

## Что заменить при копировании

- **Группу:** `UIRefTooltip`.
- **Реакцию hover:** `ui_tooltip_pointing` (в `TooltipHelp` и `TooltipArea`).
- **Цвета/форматы:** `TooltipHelp*`, `TooltipAreaIdle`, `TooltipTitleFormat.txt`, `TooltipMessageFormat.txt`, `TooltipHelpGlyphFormat.txt`.

## Ограничения

- Автовысота приблизительная (оценка по ширине символов); для нестандартного шрифта/текста передавайте `height` вручную.
- Нет стрелки-указателя и следования за курсором — подсказка привязана к прямоугольнику якоря.
- Прозрачная зона — это кнопка, поэтому она перехватывает клики; используйте её поверх нужной области или задайте `priority` в `opts`, если под ней есть другие интерактивные элементы.
- Нет форматированного текста (HTML/иконок) в сообщении, нет нескольких колонок/строк-подсказок.
- Popup позиционируется в момент открытия: если якорь/окно переместятся при открытой подсказке, она останется на месте (нужно скрыть и показать заново).
- Нет глобального Esc/клика вне для закрытия — скрытие по уходу курсора с триггера или через `Hide()`.
