# SettingsForm

Форма настроек в стиле BossMarkersV1: секции с плоской шапкой 36 px и голубым акцентом, строки 44 px с переключателем или полем ввода, нижняя панель со статусом и кнопками «Сбросить» / «Сохранить».

![preview](preview.png)

## Зависимости

`SettingsForm` — составной модуль. Вместе с ним нужно скопировать:

| Модуль | Что используется | Группа |
|---|---|---|
| [Checkbox](../Checkbox/README.md) | `UICheckbox` для строк-переключателей | `UIRefCheckbox` |
| [Input](../Input/README.md) | `UIInput` для строк-полей | `UIRefInput` |
| [TextButton](../TextButton/README.md) | `UITextButton` для кнопок «Сбросить» / «Сохранить» | `UIRefTextButton` |

Порядок подключения скриптов: `Checkbox`, `Input`, `TextButton`, затем `SettingsForm`. Все четыре группы должны быть зарегистрированы в `widgetGroups`. `LibDnD` не требуется.

## Размеры и устройство

- Корень: панель `UiPanelBg`, ширина по умолчанию **812 px**, высота рассчитывается автоматически.
- Внутренние отступы: **12 px** слева/справа/сверху/снизу.
- Секция:
  - шапка **36 px**, плоский фон `SettingsSectionBg` `0xe61b232d`;
  - слева вертикальный акцент **3 px** `SettingsAccentBg` `0xff58c8ea`;
  - заголовок: `AllodsSystem` 13 px, `0xffd6f4ff`, отступ слева 14 px.
- Строка:
  - высота **44 px**, фон `SettingsRowBg` `0x0dffffff` (едва заметная светлая полоса поверх `UiPanelBg`);
  - заголовок: `AllodsSystem` 13 px, `0xffe8f6ff`, слева 14 px;
  - описание: `AllodsSystem` 11 px, `0xff9fb4c8`, под заголовком; если описания нет, заголовок центрируется по высоте строки;
  - переключатель (`type = "toggle"`): чекбокс 16×16 справа с отступом 14 px;
  - поле (`type = "input"`): `Input` 32 px справа, ширина по умолчанию **220 px** (`inputWidth`).
- Зазор между секциями: **8 px**.
- Нижняя панель: высота **44 px**, статус слева (`AllodsSystem` 12 px, `0xff9fdcff`), кнопки справа: `Сбросить` 110 px и `Сохранить` 130 px (primary-состояние `selected`).

## Поведение

- Любое изменение переключателя или поля помечает форму как изменённую (`IsDirty = true`) и пишет в статус `statusDirty`; вызывается `onChange(id, value, values, root)`.
- **Сохранить** вызывает `onSave(values, root)`:
  - если callback вернул `false`, сохранение отменяется, форма остаётся изменённой;
  - иначе текущие значения становятся сохранённым снимком, статус меняется на `statusSaved`.
- **Сбросить** возвращает значения последнего сохранённого снимка, обновляет контролы и вызывает `onReset(values, root)`. Это сброс несохранённых правок, а не сброс к заводским значениям.
- `disabled = true` отключает контрол строки и затемняет заголовок/описание (через `SetFormat`).
- Значения:
  - `toggle` — `boolean`;
  - `input` — обычная строка (`string`), полученная через `userMods.FromWString`; для установки можно передавать и `WString`, и строку.
- `SetValue(..., silent)` и `SetValues(..., silent)` не вызывают `onChange` при `silent = true`, но пересчитывают `IsDirty` и статус.

## Состав модуля

```text
Modules/SettingsForm/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── SettingsSectionBg.(WidgetLayerSimpleTexture).xdb
│   ├── SettingsRowBg.(WidgetLayerSimpleTexture).xdb
│   └── SettingsAccentBg.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── SettingsFormRoot.(WidgetPanel).xdb
    ├── SettingsFormSection.(WidgetPanel).xdb
    ├── SettingsFormAccent.(WidgetPanel).xdb
    ├── SettingsFormSectionTitle.(WidgetTextView).xdb
    ├── SettingsFormRow.(WidgetPanel).xdb
    ├── SettingsFormLabel.(WidgetTextView).xdb
    ├── SettingsFormDescription.(WidgetTextView).xdb
    ├── SettingsFormStatus.(WidgetTextView).xdb
    ├── SettingsFormTemplates.(UIRelatedWidgets).xdb
    ├── SettingsFormSectionTitleFormat.txt
    ├── SettingsFormLabelFormat.txt
    ├── SettingsFormDescriptionFormat.txt
    └── SettingsFormStatusFormat.txt
```

## Как подключить

1. Скопировать `Modules/SettingsForm`, а также `Modules/Checkbox`, `Modules/Input`, `Modules/TextButton`.
2. Подключить скрипты в порядке: `Checkbox`, `Input`, `TextButton`, `SettingsForm`.
3. Зарегистрировать группы:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefCheckbox</groupName>
        <widgets href="Modules/Checkbox/Widgets/CheckboxTemplates.(UIRelatedWidgets).xdb" />
    </Item>
    <Item>
        <groupName>UIRefInput</groupName>
        <widgets href="Modules/Input/Widgets/InputTemplates.(UIRelatedWidgets).xdb" />
    </Item>
    <Item>
        <groupName>UIRefTextButton</groupName>
        <widgets href="Modules/TextButton/Widgets/TextButtonTemplates.(UIRelatedWidgets).xdb" />
    </Item>
    <Item>
        <groupName>UIRefSettingsForm</groupName>
        <widgets href="Modules/SettingsForm/Widgets/SettingsFormTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

4. Создать форму:

```lua
local form = UISettingsForm.Create(parent, "MySettingsForm", 16, 16, 812, {
    saveLabel = Wide("Сохранить"),
    resetLabel = Wide("Сбросить"),
    statusSaved = Wide("Сохранено"),
    statusDirty = Wide("Есть несохранённые изменения"),
    sections = {
        {
            id = "notifications",
            title = Wide("Уведомления"),
            rows = {
                {
                    id = "hints",
                    type = "toggle",
                    label = Wide("Показывать подсказки"),
                    description = Wide("Подсказки о механиках босса во время боя."),
                    value = true,
                },
                {
                    id = "sound",
                    type = "toggle",
                    label = Wide("Звук"),
                    description = Wide("Проигрывать звук при появлении новой механики."),
                    value = false,
                },
            },
        },
        {
            id = "display",
            title = Wide("Отображение"),
            rows = {
                {
                    id = "profile",
                    type = "input",
                    label = Wide("Название профиля"),
                    description = Wide("Используется в списке сохранённых наборов."),
                    value = "BossMarkers",
                    placeholder = Wide("Мой профиль"),
                    inputWidth = 220,
                },
                {
                    id = "delay",
                    type = "input",
                    label = Wide("Задержка, сек"),
                    description = Wide("Пауза перед показом маркера."),
                    value = "0.5",
                    placeholder = Wide("0"),
                    inputWidth = 120,
                },
            },
        },
    },
    onChange = function(id, value, values, root) end,
    onSave = function(values, root)
        -- сохранить values в конфиг; вернуть false, чтобы отменить сохранение
        return true
    end,
    onReset = function(values, root) end,
})
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UISettingsForm.Create(parent, name, x, y, width, opts)` | Создать форму. Возвращает корневой виджет |
| `UISettingsForm.GetValues(root)` | Копия таблицы текущих значений |
| `UISettingsForm.GetValue(root, id)` | Значение строки |
| `UISettingsForm.SetValue(root, id, value, silent)` | Задать значение; `silent = true` — без `onChange` |
| `UISettingsForm.SetValues(root, values, silent)` | Задать несколько значений |
| `UISettingsForm.IsDirty(root)` | Есть ли несохранённые изменения |
| `UISettingsForm.Save(root)` | Выполнить сохранение (с `onSave`) |
| `UISettingsForm.Reset(root, silent)` | Вернуть последний сохранённый снимок |
| `UISettingsForm.SetStatus(root, text)` | Показать произвольный статус (например, ошибку) |
| `UISettingsForm.SetStatusTexts(root, savedText, dirtyText)` | Локализовать статусы |
| `UISettingsForm.SetButtonLabels(root, saveLabel, resetLabel)` | Локализовать кнопки |
| `UISettingsForm.SetSectionTitle(root, sectionId, title)` | Заменить заголовок секции |
| `UISettingsForm.SetLabel(root, rowId, label, description)` | Заменить заголовок/описание строки (`nil` — не менять) |
| `UISettingsForm.SetPlaceholder(root, rowId, placeholder)` | Заменить плейсхолдер поля |
| `UISettingsForm.SetEnabled(root, rowId, enabled)` | Включить/отключить строку |
| `UISettingsForm.GetControl(root, rowId)` | Виджет контрола строки (`Checkbox` или `Input`) |
| `UISettingsForm.Refresh(root)` | Пересчитать раскладку и статус |
| `UISettingsForm.Destroy(root)` | Удалить форму |

`opts`: `sections`, `footer` (по умолчанию `true`), `saveLabel`, `resetLabel`, `statusSaved`, `statusDirty`, `onChange`, `onSave`, `onReset`.

Секция: `{ id, title, rows = { ... } }`.

Строка:
- общие поля: `id`, `type` (`"toggle"` или `"input"`), `label`, `description`, `disabled`;
- `toggle`: `value` (boolean);
- `input`: `value` (строка), `placeholder`, `inputWidth` (по умолчанию 220).

## Что заменить при копировании

- **Группу:** `UIRefSettingsForm`.
- **Тексты статусов по умолчанию:** `Saved` / `Unsaved changes` (в витрине передаются локализованные).
- **Цвета:** `SettingsSectionBg`, `SettingsRowBg`, `SettingsAccentBg`; цвета текста при необходимости — в HTML-форматах и константах `*_FORMAT` helper-скрипта.

## Ограничения

- Нет внутренней прокрутки: высота формы растёт по количеству строк. Для длинных форм помещайте её в `WidgetScrollableContainer` (см. модуль `List`).
- Нет выпадающих списков, слайдеров, радиокнопок и вложенных секций — только `toggle` и `input`.
- Секции не сворачиваются (для этого есть отдельный модуль `Accordion`).
- Нет встроенной валидации: используйте `onSave`, возвращая `false`, и `SetStatus` для сообщения об ошибке.
- `SetEnabled` меняет только контрол и цвета заголовка/описания; строка не скрывается.
