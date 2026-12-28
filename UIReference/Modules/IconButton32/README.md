# IconButton32

Квадратная кнопка 32×32 в стиле BossMarkersV1: фон и состояния взяты из текстур `UiButton*` аддона BossMarkersV1, иконка по умолчанию — `SettingsIcon` оттуда же.

![preview](preview.png)

> На превью иконка нарисована шрифтом для наглядности; в игре используется `SettingsIcon` (16×16).

## Размер и состояния

| Состояние | Как включается | Вид |
|---|---|---|
| Обычное | вариант 0 | `UiButtonNormal`: тёмная кнопка, серая рамка |
| Наведение | автоматически | `UiButtonHoverMuted`: лёгкое затемнение обычного фона, без яркой рамки |
| Нажатие | автоматически | `UiButtonPressed`: голубая рамка |
| Выбрано | `SetSelected(button, true)` | `UiButtonSelected`: голубая рамка, остаётся и при наведении |
| Недоступно | `SetEnabled(button, false)` | `UiButtonDisabled`: обесцвеченный фон, серая иконка/текст |

Hover намеренно не использует `UiButtonHover` с яркой рамкой: после снятия `selected` под курсором не должно оставаться контура, похожего на выбранное состояние. Голубая рамка теперь только у `selected` и на мгновение у нажатия, а наведение слегка затемняет обычный фон.

Размер фиксированный: **32×32**. Внутренний слот иконки — 16×16 в точке `(8, 8)`. Вместо иконки можно показать короткий текст (`X`, `...`, `RU`); текст лежит в отдельном `WidgetTextView` на всю кнопку и центрируется по обеим осям.

## Состав модуля

```text
Modules/IconButton32/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiButtonNormal.*
│   ├── UiButtonHover.*
│   ├── UiButtonPressed.*
│   ├── UiButtonSelected.*
│   ├── UiButtonDisabled.(WidgetLayerTiledTexture).xdb
│   ├── UiButtonHoverMuted.(WidgetLayerTiledTexture).xdb
│   ├── SettingsIcon.*
│   └── SettingsIconDisabled.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── IconButton32.(WidgetButton).xdb
    ├── IconButton32Icon.(WidgetPanel).xdb
    ├── IconButton32IconDisabled.(WidgetPanel).xdb
    ├── IconButton32Text.(WidgetTextView).xdb
    ├── IconButton32TextDisabled.(WidgetTextView).xdb
    ├── IconButton32Templates.(UIRelatedWidgets).xdb
    ├── IconButton32TextFormat.txt
    └── IconButton32TextDisabledFormat.txt
```

## Как подключить

1. Скопировать папку `Modules/IconButton32` в аддон.
2. Зарегистрировать группу шаблонов в `AddonDesc.(UIAddon).xdb`:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefIconButton32</groupName>
        <widgets href="Modules/IconButton32/Widgets/IconButton32Templates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Подключить `Scripts/example.lua` в `ScriptFileRefs` (он сам регистрирует реакцию и создаёт таблицу `IconButton32`) и создать кнопку:

```lua
local button = IconButton32.Create(panel, "SettingsButton", 24, 24)
IconButton32.SetSelected(button, true)
IconButton32.SetText(button, "X")          -- текст вместо иконки, по центру
IconButton32.SetEnabled(button, false)      -- серый фон + серая иконка/текст
IconButton32.SetIcon(button)                -- обратно иконка
IconButton32.BindClick(button, function(b)
    IconButton32.SetSelected(b, not IconButton32.IsSelected(b))
end)
```

Без helper-скрипта можно собрать то же вручную: переключать `SetVariant(0/1)`, `Enable(false)`, показывать нужного ребёнка (`IconButton32Icon`, `IconButton32IconDisabled`, `IconButton32Text`, `IconButton32TextDisabled`) и передавать текст в оба текстовых виджета.

Оптическое центрирование: у `AllodsSystem` глифы `X` и `...` сидят в строке по-разному. По замеру на скриншоте `X` оказывается примерно на 1,4 px левее и на 2 px выше центра, а `...` — на 2 px ниже. Поэтому helper сдвигает текстовый слой: для `X` на `(1, +2)`, для `...` на `(1, -2)`. Для других строк смещение можно поправить в `TextOffset()`.

## Что заменить при копировании

- **Имя реакции.** В модуле используется `ui_icon_button_click`. Лучше заменить на префикс аддона, например `mymod_icon_button_click`.
- **Имя группы шаблонов.** `UIRefIconButton32` — имя из витрины; можно оставить или переименовать вместе со ссылкой в `example.lua`.
- **Иконку.** По умолчанию `IconButton32Icon.(WidgetPanel).xdb` использует `SettingsIcon`. Для своей иконки замените ссылку в `IconButton32Icon` и `IconButton32IconDisabled` (вторая должна быть обесцвеченной — `Grayed=true` или отдельная серая текстура).

## Кодировка текстовых файлов

!!! Все `.txt` в модуле (форматы текста, `name.txt`, `desc.txt`) сохранены в **UTF-16LE с BOM**. Если пересохранить формат в UTF-8, текст просто перестанет отображаться в игре, хотя ошибок в лог не будет.

## Ограничения

- Одна иконка 16×16, без бейджа и всплывающей подсказки.
- Текст не обрезается и не масштабируется: рассчитан на 1–3 символа (`X`, `...`, `RU`).
- Кнопка не хранит выбранное состояние в конфиге — это делает вызывающий код или helper.
- Для disabled нужны отдельные grayed-слои: движок не перекрашивает дочерние виджеты автоматически.

## Источник стиля

- `BossMarkersV1/Textures/UiButton*.tga`, `.bin`, `.xdb`
- `BossMarkersV1/Textures/SettingsIcon.*`
- `BossMarkersV1/Widgets/Button.(WidgetButton).xdb` — структура вариантов
- `BossMarkersV1/Widgets/SettingsButton.(WidgetButton).xdb` — иконка-кнопка
