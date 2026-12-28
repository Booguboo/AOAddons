# RadioGroup

Вертикальный список радиокнопок в стиле витрины: круглый индикатор **16×16**, подпись 14 px, подсветка строки при наведении и выборе, одиночный выбор и `onChange`.

![preview](preview.png)

## Размеры и устройство

- Группа: ширина **280 px** по умолчанию (минимум 120), высота считается по числу опций: `N × 32 + (N − 1) × 2`; фон отсутствует, `TransparentInput = false` + `PickChildrenOnly = true` — сама группа ввод не перехватывает, клики получают только строки опций.
- Строка опции: `WidgetButton` на всю ширину группы, высота **32 px**, шаг **34 px** (зазор 2 px).
- Индикатор: `RadioMark` **16×16** (`x = 8`, `y = 8`), круглая текстура 16×16 (DXT5):
  - `RadioOff` — серое кольцо `#7f8f9c`, тёмная середина;
  - `RadioOffHover` — светлое кольцо `#d6f4ff`;
  - `RadioOn` — голубое кольцо `#58c8ea` и светлая точка `#d6f4ff`;
  - `RadioOnHover` — кольцо `#9fe6ff` и белая точка;
  - `RadioOffDisabled` / `RadioOnDisabled` — те же текстуры с `Color 0xff8f9ba5` и `Grayed = true`.
- Подпись: `AllodsSystem` 14 px, `0xffe8f6ff`, с обводкой `0x05080c`, слева (`x = 32`, высота 32, ширина `width - 36`). Для disabled — `0xff7f95aa`.
- Фон строки (`WidgetLayerSimpleTexture`):
  - обычная — прозрачная `0x00ffffff`;
  - hover — `0x1fffffff`;
  - нажатие — `0x30ffffff`;
  - выбранная — `0x263b4d60`;
  - выбранная + hover — `0x383b4d60`.

## Поведение

- В группе выбран ровно один `id` (или ни одного, если `selectedId` не передан / сброшен через `SetSelected(root, nil)`).
- Клик по строке вызывает реакцию `ui_radio_select`; helper переключает `selectedId`, обновляет фон строки и индикатор и вызывает `onChange(root, id, option)`.
- Клик по уже выбранной строке не вызывает `onChange`.
- `disabled`-опция (`disabled = true`) не выбирается кликом: её строка отключена, индикатор и подпись серые. Программный `SetSelected` при этом может выбрать такую опцию.
- `SetEnabled(root, false)` отключает всю группу: все строки становятся серыми и не реагируют на клики; `SetEnabled(root, true)` возвращает управление.
- При наведении на строку `reactionOnPointing` (`ui_radio_pointing`) переключает индикатор на hover-текстуру; при уходе курсора возвращается обычная/выбранная текстура.
- Поддерживается несколько независимых групп на одном экране.

## Состав модуля

```text
Modules/RadioGroup/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── RadioOff.* / RadioOffHover.* / RadioOn.* / RadioOnHover.*
│   │   (tga, UITexture.bin/xdb, UITextureElement.xdb, WidgetLayerSimpleTexture.xdb)
│   ├── RadioOffDisabled.(WidgetLayerSimpleTexture).xdb
│   ├── RadioOnDisabled.(WidgetLayerSimpleTexture).xdb
│   └── RadioRowIdle/Hover/Pressed/Selected/SelectedHover.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── RadioRoot.(WidgetPanel).xdb
    ├── RadioRow.(WidgetButton).xdb
    ├── RadioMark.(WidgetButton).xdb
    ├── RadioLabel.(WidgetTextView).xdb
    ├── RadioGroupTemplates.(UIRelatedWidgets).xdb
    └── RadioLabelFormat.txt
```

## Как подключить

1. Скопировать `Modules/RadioGroup`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefRadioGroup</groupName>
        <widgets href="Modules/RadioGroup/Widgets/RadioGroupTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать группу:

```lua
local radio = UIRadioGroup.Create(parent, "ModeRadio", 16, 16, 280, {
    items = {
        { id = "auto", label = Wide("Автоматически") },
        { id = "high", label = Wide("Высокое") },
        { id = "low", label = Wide("Низкое") },
        { id = "off", label = Wide("Отключено"), disabled = true },
    },
    selectedId = "auto",
    onChange = function(root, id, option)
        -- id = "high", option.label, option.data
    end,
})

UIRadioGroup.SetSelected(radio, "high")
UIRadioGroup.SetOptionLabel(radio, "high", Wide("Максимум"))
UIRadioGroup.SetOptionEnabled(radio, "off", true)
UIRadioGroup.SetEnabled(radio, false)
```

`items` принимает и простой список меток (`{ Wide("A"), Wide("B") }` — id будут `"1"`, `"2"`), и таблицы `{ id, label, disabled, data }`.

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIRadioGroup.Create(parent, name, x, y, width, opts)` | Создать группу. `opts`: `items`, `selectedId`, `disabled`, `priority`, `onChange` |
| `UIRadioGroup.GetSelected(root)` / `GetSelectedItem(root)` / `GetOptions(root)` | Выбранный `id`, выбранная опция или копия списка опций |
| `UIRadioGroup.SetSelected(root, id, silent)` | Выбрать опцию по `id`; `nil` снимает выбор; `silent = true` не вызывает `onChange` |
| `UIRadioGroup.SetOptionLabel(root, id, label)` | Заменить подпись опции (например, при смене языка) |
| `UIRadioGroup.SetOptionEnabled(root, id, enabled)` / `IsOptionEnabled(root, id)` | Включить/отключить отдельную опцию |
| `UIRadioGroup.SetEnabled(root, enabled)` / `IsEnabled(root)` | Включить/отключить всю группу |
| `UIRadioGroup.BindChange(root, callback)` | Назначить/снять обработчик выбора |
| `UIRadioGroup.Refresh(root)` | Переприменить форматы, состояния строк и индикаторов |
| `UIRadioGroup.Destroy(root)` | Удалить группу и все строки |

`option` в `onChange` и `GetSelectedItem`: `{ id, label, disabled, data }`.

## Что заменить при копировании

- **Группу:** `UIRefRadioGroup`.
- **Реакции:** `ui_radio_select` (клик по строке) и `ui_radio_pointing` (hover индикатора).
- **Текстуры индикатора:** `RadioOff`, `RadioOffHover`, `RadioOn`, `RadioOnHover`, `RadioOffDisabled`, `RadioOnDisabled`.
- **Фон строк:** `RadioRowIdle`, `RadioRowHover`, `RadioRowPressed`, `RadioRowSelected`, `RadioRowSelectedHover`.
- **Формат подписи:** `RadioLabelFormat.txt` и константы `LABEL_FORMAT` / `LABEL_DISABLED_FORMAT` в `example.lua`.
- **Геометрию:** `ROW_HEIGHT`, `ROW_GAP`, `MARK_X`, `MARK_Y`, `LABEL_X` в начале `example.lua`.

## Ограничения

- Только вертикальный список; горизонтального/сегментного режима и колонок нет.
- Нет клавиатурной навигации (стрелки/Tab) и выбора по клику вне строки: строка занимает всю ширину группы.
- Подписи однострочные, без переноса; длинный текст обрезается шириной строки.
- Состав опций фиксируется при создании; для другого набора опций пересоздайте группу.
- `id` опций должны быть уникальными внутри группы.
- Hover-кольцо зависит от `reactionOnPointing`; если в вашем аддоне реакция не приходит, останутся только фон строки и обычные состояния.
