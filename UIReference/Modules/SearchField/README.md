# SearchField

Поле поиска в стиле витрины: `UiInsetBg`, иконка лупы 16×16, плейсхолдер, кнопка очистки `X` при непустом тексте и акцент фокуса.

![preview](preview.png)

## Размеры и устройство

- Корень: ширина **280 px** по умолчанию (минимум 160), высота **32 px**, `UiInsetBg` (`WidgetLayerTiledTexture`).
- Иконка лупы: **16×16** (`SearchIcon`, `x = 10`, `y = 8`), белая текстура 64×64 с цветом слоя `0xff9fb4c8`.
- Поле ввода `WidgetEditLine`: `x = 32`, `y = 4`, высота **24**, ширина `width - 62` (слева 32 px под иконку и отступ, справа 30 px под кнопку очистки), лимит 200 символов.
- Плейсхолдер: `AllodsSystem` 13 px, `0xff7c8b98`, слева; показывается только когда поле пустое и не в фокусе (в disabled остаётся видимым и затемняется вместе с полем).
- Кнопка очистки: **20×20** (`x = width - 28`, `y = 6`), символ `X` 12 px `0xff9fb4c8`; фон:
  - idle — `0x00ffffff`;
  - hover — `0x1fffffff`;
  - pressed — `0x30ffffff`.
- Акцент фокуса: полоса **2 px** (`x = 8`, `y = 28`, ширина `width - 16`), цвет `0xff58c8ea`; видна только в фокусе и не в disabled.
- `disabled`: корень и поле отключаются, всё поле затемняется через `SetFade(0.4)`, кнопка `X` и акцент фокуса скрываются, фокус снимается.

## Поведение

- Ввод текста вызывает `onChange(root, rawWString, plainString)`; плейсхолдер скрывается, кнопка `X` появляется.
- Клик по `X` (реакция `ui_search_clear_click`): очищает текст, возвращает фокус в поле и вызывает `onClear(root)`, затем `onChange(root, "", "")`.
- `Enter` (реакция `ui_search_enter`) вызывает `onSubmit(root, rawWString, plainString)`.
- `Esc` (реакция `ui_search_esc`): если текст был — очищает его (вызываются `onClear` и `onChange("")`), затем снимает фокус и вызывает `onEscape(root, hadText)`.
- `reactionFocusChanged` (`ui_search_focus`) обновляет плейсхолдер и акцент, вызывает `onFocus(root, focused)`.
- Программные `SetText` / `Clear` меняют текст без вызова `onChange`.
- `SetEnabled(root, false)` отключает ввод и кнопку очистки; `SetEnabled(root, true)` возвращает.

## Состав модуля

```text
Modules/SearchField/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiInsetBg.*
│   ├── UiCursorLayer.(WidgetLayerSimpleTexture).xdb
│   ├── UiSelectLayer.(WidgetLayerSimpleTexture).xdb
│   ├── SearchIcon.* (tga, UITexture.bin/xdb, UITextureElement.xdb)
│   ├── SearchIconIdle.(WidgetLayerSimpleTexture).xdb
│   ├── SearchFocusAccent.(WidgetLayerSimpleTexture).xdb
│   └── SearchClearIdle/Hover/Pressed.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── SearchRoot.(WidgetPanel).xdb
    ├── SearchIcon.(WidgetPanel).xdb
    ├── SearchFocus.(WidgetPanel).xdb
    ├── SearchEdit.(WidgetEditLine).xdb
    ├── SearchPlaceholder.(WidgetTextView).xdb
    ├── SearchClearButton.(WidgetButton).xdb
    ├── SearchClearGlyph.(WidgetTextView).xdb
    ├── SearchFieldTemplates.(UIRelatedWidgets).xdb
    ├── SearchPlaceholderFormat.txt
    └── SearchClearGlyphFormat.txt
```

## Как подключить

1. Скопировать `Modules/SearchField`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefSearchField</groupName>
        <widgets href="Modules/SearchField/Widgets/SearchFieldTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать поле:

```lua
local search = UISearchField.Create(parent, "Search", 16, 16, 280, {
    placeholder = Wide("Поиск по названию..."),
    text = "",
    onChange = function(root, raw, plain)
        -- plain = обычная строка для фильтрации
    end,
    onSubmit = function(root, raw, plain)
        -- Enter
    end,
    onClear = function(root)
        -- нажали X или Esc очистил текст
    end,
    onEscape = function(root, cleared)
        -- cleared = true, если Esc очистил текст
    end,
    onFocus = function(root, focused) end,
})

UISearchField.SetPlaceholder(search, Wide("Поиск по рейду..."))
UISearchField.SetText(search, Wide("Рейд"))
UISearchField.Focus(search)
UISearchField.SetEnabled(search, false)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UISearchField.Create(parent, name, x, y, width, opts)` | Создать поле; `opts`: `placeholder`, `text`, `disabled`, `clearGlyph`, `priority`, `onChange`, `onSubmit`, `onClear`, `onEscape`, `onFocus` |
| `UISearchField.GetText(root)` | Текущее значение (`WString`) |
| `UISearchField.GetPlainText(root)` | Текущее значение обычной строкой |
| `UISearchField.SetText(root, value)` | Установить текст без вызова `onChange` |
| `UISearchField.Clear(root)` | Очистить текст без вызова `onChange` |
| `UISearchField.SetPlaceholder(root, value)` | Заменить плейсхолдер |
| `UISearchField.Focus(root)` / `Blur(root)` | Поставить/снять фокус |
| `UISearchField.SetEnabled(root, enabled)` / `IsEnabled(root)` | Включить/отключить поле |
| `UISearchField.SetClearGlyph(root, glyph)` | Заменить символ кнопки очистки (по умолчанию `X`) |
| `UISearchField.BindChange` / `BindSubmit` / `BindClear` / `BindEscape` / `BindFocus` | Назначить обработчики |
| `UISearchField.Destroy(root)` | Удалить поле и очистить записи helper-а |

## Что заменить при копировании

- **Группу:** `UIRefSearchField`.
- **Реакции:** `ui_search_changed`, `ui_search_enter`, `ui_search_esc`, `ui_search_focus`, `ui_search_clear_click`.
- **Иконку:** `SearchIcon` (64×64) и цвет слоя `SearchIconIdle` (`0xff9fb4c8`).
- **Акцент/кнопку X:** `SearchFocusAccent`, `SearchClearIdle/Hover/Pressed`.
- **Форматы:** `SearchPlaceholderFormat.txt`, `SearchClearGlyphFormat.txt`.
- **Геометрию:** константы `ICON_X`, `EDIT_X`, `EDIT_RIGHT_INSET`, `CLEAR_SIZE`, `CLEAR_X_RIGHT`, `FOCUS_*` в `example.lua`.

## Ограничения

- Только однострочный ввод; лимит 200 символов, ширина задаётся при создании (отдельного `SetWidth` нет).
- `Esc` всегда очищает текст (если он есть) и снимает фокус; двухшагового сценария «первый Esc — очистка, второй — закрытие» нет.
- Плейсхолдер скрывается сразу при фокусе, даже если поле пустое.
- Нет встроенной задержки/дебаунса, подсказок, истории или выпадающих результатов — обрабатывайте `onChange`/`onSubmit` снаружи.
- Иконка статична (не меняется на крестик/крестик очистки), кнопка очистки появляется только при непустом тексте.
- Цвета и размеры фиксированы в текстурах/форматах; для другой темы замените ассеты и константы.
