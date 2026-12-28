# TextButton

Текстовая кнопка высотой 32 px в стиле BossMarkersV1: округлый фон `UiButton*`, центрированная подпись и варианты normal / hover / pressed / selected / danger / disabled.

![preview](preview.png)

## Размер и состояния

- Высота фиксированная: **32 px**.
- Ширина задаётся при создании, по умолчанию **120 px** (удобны 88, 120, 160 и т. п.).
- Подпись — отдельный `WidgetTextView` на всю ширину кнопки, `AllodsSystem` 13 px, по центру; слой сдвинут на 1 px вниз для оптического центрирования.

| Состояние | Как включается | Вид |
|---|---|---|
| Обычное | вариант 0 | `UiButtonNormal`, светлый текст `0xffe8f6ff` |
| Наведение | автоматически | `UiButtonHoverMuted`: лёгкое затемнение без яркой рамки |
| Нажатие | автоматически | `UiButtonPressed`: голубая рамка |
| Выбрано | `SetSelected(button, true)` | `UiButtonSelected`: голубая рамка остаётся и при наведении |
| Danger | `SetDanger(button, true)` | обычный фон, красный текст `0xffff4a4a` |
| Disabled | `SetEnabled(button, false)` | `UiButtonDisabled` + серый текст `0xff7c8b98`, реакции заблокированы |

`selected` можно использовать и как «основное» действие, и как кнопку-переключатель: логику переключения держит вызывающий код.

## Состав модуля

```text
Modules/TextButton/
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
│   └── UiButtonHoverMuted.(WidgetLayerTiledTexture).xdb
└── Widgets/
    ├── TextButton.(WidgetButton).xdb
    ├── TextButtonText.(WidgetTextView).xdb
    ├── TextButtonTextDanger.(WidgetTextView).xdb
    ├── TextButtonTextDisabled.(WidgetTextView).xdb
    ├── TextButtonTemplates.(UIRelatedWidgets).xdb
    ├── TextButtonFormat.txt
    ├── TextButtonDangerFormat.txt
    └── TextButtonDisabledFormat.txt
```

## Как подключить

1. Скопировать `Modules/TextButton` в аддон и подключить `Scripts/example.lua`.
2. Зарегистрировать группу шаблонов:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefTextButton</groupName>
        <widgets href="Modules/TextButton/Widgets/TextButtonTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать кнопку:

```lua
local button = UITextButton.Create(parent, "SaveButton", 16, 16, 120, {
    label = Wide("Сохранить"),
    selected = false,
    danger = false,
    disabled = false,
})
UITextButton.BindClick(button, function(clicked)
    -- ...
end)

UITextButton.SetSelected(button, true)
UITextButton.SetDanger(button, true)
UITextButton.SetEnabled(button, false)
UITextButton.SetLabel(button, Wide("Готово"))
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UITextButton.Create(parent, name, x, y, width, opts)` | Создать кнопку. `opts`: `label`, `selected`, `danger`, `disabled` |
| `UITextButton.BindClick(button, callback)` | Подписка на клик (вызывается после отпускания, drag подавляется) |
| `UITextButton.SetLabel(button, text)` | Заменить подпись; принимает `WString` или строку в системной кодировке |
| `UITextButton.SetSelected(button, selected)` | Вариант 0/1 |
| `UITextButton.IsSelected(button)` | Текущее состояние selected |
| `UITextButton.SetDanger(button, danger)` | Красный текст |
| `UITextButton.SetEnabled(button, enabled)` | Блокировка и серый текст |

## Что заменить при копировании

- **Реакцию:** `ui_text_button_click` лучше заменить на префикс аддона.
- **Группу шаблонов:** `UIRefTextButton`.
- **Подписи:** helper не переводит текст; передавайте `WString` из своего `Wide(...)`/локализации.
- **Ширину:** задаётся в `Create`; текст не обрезается и не масштабируется.

## Кодировка

Все `.txt` (форматы и `name.txt`/`desc.txt`) — в **UTF-16LE с BOM**. Формат в UTF-8 не отображается в игре.

## Ограничения

- Высота фиксированная (32); для компактных кнопок 28–30 px используйте `QuickMenu` или собственный вариант.
- Нет иконки и бейджа; для иконки есть отдельный модуль `IconButton32`.
- Нет авто-переключения `selected`: его вызывает потребитель.
