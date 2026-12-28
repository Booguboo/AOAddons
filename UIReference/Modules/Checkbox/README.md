# Checkbox

Чекбокс 16×16 в стиле BossMarkersV1: `CheckOff` / `CheckOn`, отдельные hover-текстуры, серое disabled-состояние и автоматическое переключение по клику.

![preview](preview.png)

## Размер и состояния

- Размер: **16×16** (нативный размер исходных текстур; при создании можно передать другой `size`, но текстуры рассчитаны на 16).
- Вариант 0 — снят, `CheckOff` / `CheckOffHover`.
- Вариант 1 — установлен, `CheckOn` / `CheckOnHover`.
- Disabled — `CheckOffDisabled` / `CheckOnDisabled`: те же текстуры с `Grayed=true` и затемнением `0xff8f9ba5`.

| Действие | Результат |
|---|---|
| Клик | Переключает вариант и вызывает `onChange(button, checked)` |
| `SetChecked(button, checked, silent)` | Установить состояние; при `silent ~= true` вызывает `onChange` |
| `SetEnabled(button, false)` | `Enable(false)`: клики блокируются, показывается серая текстура |
| `BindChange(button, callback)` | Подписка на изменение |

Чекбокс не рисует подпись — это отдельный `WidgetTextView` рядом (как в BossMarkersV1 и BossCaller). Подпись можно сделать частью строки самостоятельно.

## Состав модуля

```text
Modules/Checkbox/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── CheckOff.*
│   ├── CheckOffHover.*
│   ├── CheckOn.*
│   ├── CheckOnHover.*
│   ├── CheckOffDisabled.(WidgetLayerSimpleTexture).xdb
│   └── CheckOnDisabled.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── Checkbox.(WidgetButton).xdb
    └── CheckboxTemplates.(UIRelatedWidgets).xdb
```

## Как подключить

1. Скопировать `Modules/Checkbox` в аддон и подключить `Scripts/example.lua`.
2. Зарегистрировать группу шаблонов:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefCheckbox</groupName>
        <widgets href="Modules/Checkbox/Widgets/CheckboxTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать чекбокс и подпись:

```lua
local cb = UICheckbox.Create(panel, "EnabledCheckbox", 32, 64, true, { size = 16 })
UICheckbox.BindChange(cb, function(button, checked)
    -- ...
end)

-- Подпись — обычный WidgetTextView справа от чекбокса
-- UICheckbox.SetChecked(cb, false, true)  -- без вызова onChange
-- UICheckbox.SetEnabled(cb, false)        -- серый disabled
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UICheckbox.Create(parent, name, x, y, checked, opts)` | Создать чекбокс. `opts`: `size` (по умолчанию 16), `disabled` |
| `UICheckbox.SetChecked(button, checked, silent)` | Установить состояние |
| `UICheckbox.IsChecked(button)` | Текущее состояние |
| `UICheckbox.SetEnabled(button, enabled)` | Блокировка/разблокировка |
| `UICheckbox.BindChange(button, callback)` | Колбэк `function(button, checked)` |

## Что заменить при копировании

- **Реакцию:** `ui_checkbox_click` лучше заменить на префикс аддона.
- **Группу шаблонов:** `UIRefCheckbox`.
- **Размер:** если нужен не 16, а 18–20 px, текстуры будут масштабироваться; для идеальной резкости лучше оставить 16.

## Ограничения

- Подпись не встроена; клик по подписи не переключает чекбокс (как в исходных аддонах).
- Нет промежуточного состояния (indeterminate).
- Всплывающей подсказки нет.
