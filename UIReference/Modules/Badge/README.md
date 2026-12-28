# Badge

Небольшой значок-счётчик, точка статуса или короткая метка в стиле витрины. Может крепиться к углу любого виджета (`Attach`) или создаваться вручную в контейнере (`Create`). Не перехватывает клики и наведение.

![preview](preview.png)

## Размеры и устройство

- Плашка (`count` и `text`): высота **18 px**, ширина динамическая, минимум **18 px**; фон — 9-slice-текстура `BadgePill*` (источник 48×48, радиус 8, тёмная обводка `#080f14`, поля `Left/Right/Top/Bottom = 8`, `MiddleX/MiddleY = 32`; углы рисуются 1:1, середина растягивается).
- Ширина плашки считается по числу символов: `max(18, ceil(длина_текста × 7.0 + 10))`.
- Точка (`dot`): **10×10**, круглая текстура `BadgeDot*` (источник 64×64).
- Текст: `AllodsSystem` 12 px, по центру:
  - `neutral` — светлый `0xfff4f8ff`;
  - `info / success / warning / danger` — тёмный `0xff061218`.
- Цвета статусов:
  - `neutral` — `#5b6b7a`;
  - `info` — `#58c8ea`;
  - `success` — `#6fd98a`;
  - `warning` — `#e6b85c`;
  - `danger` — `#e06c75` (`error` — синоним).
- Корень: `TransparentInput = true` + `PickChildrenOnly = true`, все дочерние панели и текст тоже прозрачны для ввода — бейдж не мешает кликам и hover целевого виджета.
- Приоритет по умолчанию — **840** (выше окна/ HUD, ниже контекстного меню и тултипов).

## Режимы

- **`count`** (по умолчанию): число; при `count <= 0` скрыт, если не задан `showZero = true`; если `count > max` (по умолчанию `max = 99`), показывается `max + "+"` (`99+`).
- **`text`**: короткая строка; скрыт, если текст пустой.
- **`dot`**: точка без текста; видна, пока не скрыта через `SetVisible(false)`.

`SetCount`, `SetText`, `SetDot` переключают режим и сразу пересчитывают ширину, позицию и видимость.

## Привязка к виджету

`UIBadge.Attach(target, opts)` поддерживает два варианта:

1. **На уровне экрана (по умолчанию, без `parent`)** — бейдж создаётся на `mainForm` с приоритетом `840`, координаты берутся из `target:GetRealRect()` и переводятся в виртуальные через `common.GetPosConverterParams()`. Если цель переместилась/изменила размер, вызовите `UIBadge.Reposition(badge)`.
2. **Внутри контейнера (`opts.parent = card`)** — бейдж добавляется в `card` и позиционируется в локальных координатах цели (если цель — прямой ребёнок контейнера, используются `GetPlacementPlain()`; иначе разница экранных прямоугольников). Бейдж перемещается и скрывается вместе с контейнером.

Углы (`corner`):

- `top-right` (по умолчанию): `x = target.right − badgeW + 6`, `y = target.top − badgeH / 2`;
- `top-left`: `x = target.left − 6`, `y = target.top − badgeH / 2`;
- `bottom-right`: `x = target.right − badgeW + 6`, `y = target.bottom − badgeH / 2`;
- `bottom-left`: `x = target.left − 6`, `y = target.bottom − badgeH / 2`.

К координатам добавляются `offsetX` / `offsetY` (или `offset = { x, y }`). В экранном режиме итоговая позиция прижимается к границам экрана.

## Состав модуля

```text
Modules/Badge/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── BadgePillNeutral|Info|Success|Warning|Danger.*
│   │   (tga, UITexture.bin/xdb, UITextureElement.xdb, WidgetLayerTiledTexture.xdb)
│   └── BadgeDotNeutral|Info|Success|Warning|Danger.*
│       (tga, UITexture.bin/xdb, UITextureElement.xdb, WidgetLayerSimpleTexture.xdb)
└── Widgets/
    ├── BadgeRoot.(WidgetPanel).xdb
    ├── BadgeLabel.(WidgetTextView).xdb
    ├── BadgeBgNeutral|Info|Success|Warning|Danger.(WidgetPanel).xdb
    ├── BadgeDotNeutral|Info|Success|Warning|Danger.(WidgetPanel).xdb
    ├── BadgeTemplates.(UIRelatedWidgets).xdb
    └── BadgeLabelFormat.txt
```

## Как подключить

1. Скопировать `Modules/Badge`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefBadge</groupName>
        <widgets href="Modules/Badge/Widgets/BadgeTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Привязать бейдж к кнопке:

```lua
local icon = -- ваш виджет-кнопка

local badge = UIBadge.Attach(icon, {
    count = 5,
    max = 99,
    kind = "info",          -- neutral | info | success | warning | danger
    corner = "top-right",   -- top-left | top-right | bottom-left | bottom-right
    offsetX = 0, offsetY = 0,
    priority = 840,
})

UIBadge.SetCount(badge, 120)        -- покажет 99+
UIBadge.SetKind(badge, "danger")
UIBadge.SetVisible(badge, false)
UIBadge.SetVisible(badge, true)

-- Текстовая метка и точка:
local label = UIBadge.Attach(button, { mode = "text", text = Wide("NEW"), kind = "warning" })
local dot = UIBadge.Attach(icon2, { mode = "dot", kind = "success" })

-- Локальная привязка внутри карточки:
local localBadge = UIBadge.Attach(cardButton, {
    parent = card,
    count = 3,
    kind = "neutral",
    corner = "bottom-right",
})
```

Ручное создание без якоря:

```lua
local badge = UIBadge.Create(parent, "MyBadge", 100, 40, { count = 7, kind = "neutral" })
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIBadge.Create(parent, name, x, y, opts)` | Создать бейдж вручную; `parent = nil` — на `mainForm` |
| `UIBadge.Attach(target, opts)` | Создать бейдж у угла `target`; `opts.parent` включает локальный режим |
| `UIBadge.SetCount(root, count)` | Режим счётчика; значение `> max` показывается как `max+` |
| `UIBadge.SetMax(root, max)` | Изменить потолок счётчика (по умолчанию 99) |
| `UIBadge.SetText(root, text)` | Режим текстовой метки |
| `UIBadge.SetDot(root, dot)` | Включить/выключить режим точки |
| `UIBadge.SetMode(root, mode)` | Явно задать `"count"`, `"text"` или `"dot"` |
| `UIBadge.SetKind(root, kind)` | Сменить статус/цвет |
| `UIBadge.SetVisible(root, visible)` / `IsVisible(root)` | Ручное скрытие/показ и проверка видимости |
| `UIBadge.SetAnchor(root, target)` | Сменить якорь (`nil` — оставить ручные координаты) |
| `UIBadge.SetCorner(root, corner)` / `SetOffset(root, ox, oy)` | Изменить угол и отступ |
| `UIBadge.GetSize(root)` | Текущие ширина и высота |
| `UIBadge.Reposition(root)` | Пересчитать позицию/размер после перемещения цели |
| `UIBadge.Refresh(root)` | Полностью переприменить состояние |
| `UIBadge.Destroy(root)` | Удалить бейдж |

`opts` для `Create` / `Attach`: `mode`, `count`, `value`, `max`, `text`, `kind`, `corner`, `offsetX`, `offsetY`, `offset`, `anchor`, `visible`, `showZero`, `priority`, `parent`, `name`.

## Что заменить при копировании

- **Группу:** `UIRefBadge`.
- **Цвета/формы:** `BadgePill*` (9-slice 48×48, поля 8/32) и `BadgeDot*` (64×64) — статусы `Neutral/Info/Success/Warning/Danger`.
- **Формат текста:** `BadgeLabelFormat.txt` и константы `TEXT_LIGHT_FORMAT` / `TEXT_DARK_FORMAT` в `example.lua`.
- **Размеры и отступы:** константы `CHIP_HEIGHT`, `DOT_SIZE`, `TEXT_PAD`, `CHAR_WIDTH`, `CORNER_OVERLAP_X` в начале `example.lua`.
- **Реакции:** модуль не использует реакции и не перехватывает ввод.

## Ограничения

- Ширина плашки оценивается по числу символов, а не измеряется шрифтовым движком; для нестандартных шрифтов возможен небольшой запас.
- Текст однострочный, без переноса и иконок; длинные подписи лучше не использовать.
- Нет автоматического слежения за перемещением цели: в экранном режиме после движения/ресайза цели вызывайте `Reposition`.
- В локальном режиме при `clipContent = true` у родителя часть бейджа за границей контейнера может обрезаться — держите цель с отступом от края или используйте экранный режим.
- Нет отдельного состояния `disabled` — используйте `SetVisible(false)` или статус `neutral`.
- Размеры фиксированы: высота плашки 18 px, точка 10×10; произвольные размеры и многострочные бейджи не поддерживаются.
- Экранный режим прижимает бейдж к границам экрана, поэтому у самого края он может сместиться относительно угла цели.
