# Input

Однострочное поле ввода высотой 32 px в стиле BossMarkersV1: фон `UiInsetBg`, внутри `WidgetEditLine` с курсором и выделением, плюс отдельный слой плейсхолдера.

![preview](preview.png)

## Размер и устройство

- Общая высота: **32 px**, ширина задаётся при создании, по умолчанию **240 px**.
- Внутренний `WidgetEditLine`: отступы слева/справа по 10 px, сверху/снизу по 4 px, то есть высота 24 px.
- Плейсхолдер — отдельный `WidgetTextView` поверх фона под полем ввода: `AllodsSystem` 13 px, `0xff7c8b98`, выравнивание по левому краю.
- Курсор — `UiCursorLayer` (2 px, мигание 500 мс), выделение — `UiSelectLayer` (`0x9900aaff`), как в BossMarkersV1.
- Ограничение длины: 240 символов (`maxSymbolsCount`), вставка разрешена.

Плейсхолдер показывается только когда поле пустое, не в фокусе и не disabled. При фокусе или появлении текста он скрывается.

## Поведение

| Событие | Что происходит |
|---|---|
| Ввод текста | `onChange(input, rawWString)`; плейсхолдер скрывается/показывается |
| Enter | `onEnter(input, rawWString)` |
| Esc | `onEscape(input)` |
| Получение/потеря фокуса | `onFocus(input, focused)`; плейсхолдер скрывается в фокусе |
| `SetText(input, text)` | Установить текст; принимает `WString` или строку в системной кодировке |
| `Focus(input)` | Передать фокус и поставить курсор в начало |
| `SetEnabled(input, false)` | Заблокировать root и edit line |

`GetText` возвращает нативный `WString` из `WidgetEditLine:GetText()`. Для сравнения/логики используйте `userMods.FromWString` (и `Wide`/UTF-8 конвертер аддона при необходимости).

## Состав модуля

```text
Modules/Input/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiInsetBg.*
│   ├── UiCursorLayer.(WidgetLayerSimpleTexture).xdb
│   └── UiSelectLayer.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── Input.(WidgetPanel).xdb
    ├── InputEdit.(WidgetEditLine).xdb
    ├── InputPlaceholder.(WidgetTextView).xdb
    ├── InputTemplates.(UIRelatedWidgets).xdb
    └── InputPlaceholderFormat.txt
```

## Как подключить

1. Скопировать `Modules/Input` в аддон и подключить `Scripts/example.lua`.
2. Зарегистрировать группу шаблонов:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefInput</groupName>
        <widgets href="Modules/Input/Widgets/InputTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать поле:

```lua
local input = UIInput.Create(panel, "NameInput", 16, 64, 220, {
    placeholder = Wide("Введите имя"),
    text = "",
})
UIInput.BindChange(input, function(field, rawWString) end)
UIInput.BindEnter(input, function(field, rawWString) end)
UIInput.BindEscape(input, function(field) end)
UIInput.Focus(input)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIInput.Create(parent, name, x, y, width, opts)` | Создать поле. `opts`: `placeholder`, `text`, `disabled` |
| `UIInput.SetText(input, value)` | Установить текст |
| `UIInput.GetText(input)` | Получить `WString` |
| `UIInput.Clear(input)` | Очистить |
| `UIInput.SetPlaceholder(input, value)` | Заменить плейсхолдер |
| `UIInput.Focus(input)` | Передать фокус |
| `UIInput.SetEnabled(input, enabled)` | Блокировка поля |
| `UIInput.BindChange / BindEnter / BindEscape / BindFocus` | Колбэки |

## Что заменить при копировании

- **Реакции:** `ui_input_changed`, `ui_input_enter`, `ui_input_esc`, `ui_input_focus` — добавьте префикс аддона.
- **Группу шаблонов:** `UIRefInput`.
- **Максимальную длину:** 240 символов задана в `InputEdit.(WidgetEditLine).xdb` (`maxSymbolsCount`).
- **Стиль текста:** `WidgetEditLine` использует нативный стиль ввода; при необходимости задайте `globalClassName`/`selectionClassName`.

## Ограничения

- Только однострочный ввод; многострочного поля нет.
- Ошибка валидации не входит в шаблон: показывайте текст ошибки отдельным `WidgetTextView` и меняйте фон/рамку на стороне аддона.
- Плейсхолдер не является частью `WidgetEditLine` — helper управляет отдельным `WidgetTextView`.
- Клик по 10-пиксельному отступу слева/справа не передаёт фокус полю; кликать нужно по области ввода.
