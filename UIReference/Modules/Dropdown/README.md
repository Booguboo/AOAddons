# Dropdown

Выпадающий список в стиле витрины: поле выбора **280×32** на `UiInsetBg` с текстом и шевроном, popup-панель на `UiPanelBg` со строками 28 px, hover/selected/disabled, закрытие по выбору и позиционирование с переворотом вверх у края экрана.

![preview](preview.png)

## Размеры и устройство

- Поле: ширина **280 px** по умолчанию (минимум 120), высота **32 px**, фон `UiInsetBg`; при наведении/нажатии/открытии поверх идёт лёгкая подсветка (`DropdownHitHover/Pressed/Open`).
- Текст значения: `AllodsSystem` 13 px, `0xffe8f6ff` с обводкой `0x05080c`, слева (`x = 12`); placeholder — `0xff8fa3b8`, disabled — `0xff62778c`.
- Шеврон: `ChevronDownNormal` **16×16** справа (`x = width - 28`, `y = 8`); в disabled тускнеет (`SetFade(0.45)`).
- Popup: ширина равна ширине поля; внутренние отступы 6 px; строка **28 px**, зазор **2 px**; фон `UiPanelBg`; высота = `12 + n × 28 + (n − 1) × 2`.
- Строка опции: текст 13 px слева (`x = 10`); normal `0xffe8f6ff`, selected `0xff9fdcff` + голубая подложка `0x2658c8ea`, hover `0x1fffffff`, selected+hover `0x4d58c8ea`, disabled текст `0xff62778c`.
- Позиция popup: под полем (зазор 2 px); если снизу не помещается и сверху есть место — открывается над полем; затем прижимается к краям экрана с отступом 8 px.

## Поведение

- Один активный popup на аддон: открытие другого закрывает предыдущий.
- Клик по полю открывает/закрывает список; при открытии поле получает вариант подсветки `open`.
- Клик по опции закрывает popup, обновляет выбранное значение и вызывает `onChange(root, id, item)` только если выбор изменился.
- `disabled`-опция отключается (`Enable(false)`) и не выбирается; `SetValue` на disabled-опцию возвращает `false`.
- `SetItems(root, items, opts)` пересобирает список; если `opts.selectedId` не передан, сохраняется текущий `selectedId`, пока он есть в новом списке.
- `SetValue(root, id, silent)`:
  - `id = nil` — сбросить выбор и показать placeholder;
  - `silent = true` — без вызова `onChange`.
- `SetPlaceholder`, `SetEnabled` (при отключении открытый popup закрывается), `Open/Close/Toggle/IsOpen`.
- В `disabled`-состоянии поле не реагирует на клики, текст и шеврон тускнеют.

## Состав модуля

```text
Modules/Dropdown/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiInsetBg.*
│   ├── UiPanelBg.*
│   ├── ChevronDownNormal.*
│   ├── DropdownHitIdle/Hover/Pressed/Open/OpenHover/OpenPressed.(WidgetLayerSimpleTexture).xdb
│   ├── DropdownMenuItemIdle/Hover/Pressed/Selected/SelectedHover.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── DropdownField.(WidgetPanel).xdb
    ├── DropdownValue.(WidgetTextView).xdb
    ├── DropdownArrow.(WidgetPanel).xdb
    ├── DropdownHit.(WidgetButton).xdb
    ├── DropdownPopup.(WidgetPanel).xdb
    ├── DropdownOption.(WidgetButton).xdb
    ├── DropdownOptionText.(WidgetTextView).xdb
    ├── DropdownTemplates.(UIRelatedWidgets).xdb
    ├── DropdownValueFormat.txt
    └── DropdownOptionTextFormat.txt
```

## Как подключить

1. Скопировать `Modules/Dropdown`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefDropdown</groupName>
        <widgets href="Modules/Dropdown/Widgets/DropdownTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать и использовать:

```lua
local quality = UIDropdown.Create(parent, "QualityDropdown", 16, 64, 280, {
    placeholder = Wide("Выберите значение"),
    selectedId = "high",
    items = {
        { id = "auto", label = Wide("Автоматически") },
        { id = "high", label = Wide("Высокое") },
        { id = "medium", label = Wide("Среднее") },
        { id = "low", label = Wide("Низкое") },
        { id = "off", label = Wide("Отключено"), disabled = true },
    },
    onChange = function(root, id, item)
        -- id = "low", item = { id, label, disabled, data }
    end,
})

UIDropdown.SetValue(quality, "medium")
UIDropdown.SetPlaceholder(quality, Wide("Не выбрано"))
UIDropdown.SetEnabled(quality, false)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIDropdown.Create(parent, name, x, y, width, opts)` | Создать поле. `opts`: `items`, `selectedId`, `placeholder`, `disabled`, `priority`, `onChange` |
| `UIDropdown.Toggle(root)` / `Open(root)` / `Close(root)` / `IsOpen(root)` | Управление popup |
| `UIDropdown.GetSelected(root)` | `id` выбранной опции или `nil` |
| `UIDropdown.GetSelectedItem(root)` | Копия выбранной опции `{ id, label, disabled, data }` |
| `UIDropdown.GetItems(root)` | Копия списка опций |
| `UIDropdown.SetItems(root, items, opts)` | Заменить список; `opts.selectedId` |
| `UIDropdown.SetValue(root, id, silent)` | Выбрать опцию; `id = nil` сбрасывает выбор |
| `UIDropdown.SetPlaceholder(root, text)` | Текст-заглушка при отсутствии выбора |
| `UIDropdown.SetEnabled(root, enabled)` / `IsEnabled(root)` | Включить/выключить поле |
| `UIDropdown.Refresh(root)` | Обновить отображение поля |
| `UIDropdown.Destroy(root)` | Закрыть popup и удалить поле |

Опция: `{ id, label, disabled }`; можно передавать и просто строки — тогда `id` и `label` равны строке.

## Что заменить при копировании

- **Группу:** `UIRefDropdown`.
- **Реакции:** `ui_dropdown_toggle` (поле), `ui_dropdown_option_click` (опция).
- **Цвета/подсветки:** `DropdownHit*`, `DropdownMenuItem*`, константы `VALUE_*_FORMAT` / `OPTION_*_FORMAT` в helper-скрипте.
- **Шеврон:** `ChevronDownNormal.*` и `DropdownArrow.(WidgetPanel).xdb`.

## Ограничения

- Нет прокрутки списка: popup растягивается по числу опций и может не поместиться на экране при большом списке (нужно ограничивать количество опций или делать свою прокрутку).
- Нет закрытия по клику вне popup и по Esc — закрытие по повторному клику на поле, выбору опции, открытию другого dropdown или через `Close`.
- Нет клавиатурной навигации (стрелки/Enter) и поиска по списку.
- Нет иконок и разделителей в опциях, нет мультивыбора.
- Popup позиционируется в момент открытия; если окно/родитель переместится при открытом списке, popup останется на месте (как у `ContextMenu`).
- Шеврон не меняет направление при открытии (всегда `ChevronDownNormal`); открытое состояние показывает подсветка поля.
