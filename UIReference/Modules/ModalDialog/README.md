# ModalDialog

Модальное окно в стиле BossMarkersV1: затемняющий оверлей на весь экран, панель по центру, заголовок, сообщение, поле ввода для prompt, строка ошибки и две кнопки.

![preview](preview.png)

## Зависимости

Модуль собирает диалог из уже готовых шаблонов:

- **Input** (`UIInput`, группа `UIRefInput`) — поле ввода 32 px;
- **TextButton** (`UITextButton`, группа `UIRefTextButton`) — кнопки подтверждения и отмены.

При копировании в свой аддон нужны также файлы/скрипты/группы `Input` и `TextButton`. Свои шаблоны модалки: `ModalOverlay`, `ModalPanel`, `ModalTitle`, `ModalText`, `ModalError` (группа `UIRefModal`).

## Размеры и раскладка

- Оверлей: на весь виртуальный экран, фон `OverlayLayer` = `0xaa000000`, приоритет по умолчанию **9200**.
- Панель prompt: **520×216**; панель confirm: **520×184**. Ширина/высота переопределяются через `width` / `height`.
- Отступы панели: 24 px слева/справа/снизу.
- Заголовок: 16 px, `0xffd6f4ff`, позиция `(24, 14)`, высота 28.
- Сообщение: 13 px, `0xffe8f6ff`, перенос строк, выравнивание по верху.
- Prompt: сообщение `y=48`, Input `y=80`, ошибка `y=116` (красный `0xffff4a4a`), кнопки внизу.
- Confirm: сообщение `y=52`, высота = пространство до кнопок.
- Кнопки: высота 32, ширина `(width - 48 - 12) / 2 = 230` для 520; подтверждение — в стиле `selected` (голубая рамка), отмена — обычная.

## Поведение

- Открыт может быть только один модальный диалог: новый `UIModal.Open` закрывает предыдущий без вызова `onCancel`.
- **Prompt:** поле получает фокус при открытии (и повторно через 60 мс). Enter вызывает подтверждение, Esc — отмену. Ошибка показывается через `UIModal.SetError`; если `onConfirm` вернул `false`, диалог остаётся открытым (валидация). При успехе диалог закрывается, затем ничего не вызывается.
- **Confirm:** подтверждение/отмена только кнопками; в confirm-варианте нет поля ввода и клавиатурных Enter/Esc.
- Клик по затемнению не закрывает диалог.
- При закрытии оверлей и все дочерние виджеты уничтожаются; следующий `Open` создаёт их заново.

## Состав модуля

```text
Modules/ModalDialog/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   └── OverlayLayer.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── ModalOverlay.(WidgetPanel).xdb
    ├── ModalPanel.(WidgetPanel).xdb
    ├── ModalTitle.(WidgetTextView).xdb
    ├── ModalText.(WidgetTextView).xdb
    ├── ModalError.(WidgetTextView).xdb
    ├── ModalDialogTemplates.(UIRelatedWidgets).xdb
    ├── ModalTitleFormat.txt
    ├── ModalTextFormat.txt
    └── ModalErrorFormat.txt
```

## Как подключить

1. Подключить модули `Input` и `TextButton` (скрипты + группы).
2. Скопировать `Modules/ModalDialog`, подключить `Scripts/example.lua` и зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefModal</groupName>
        <widgets href="Modules/ModalDialog/Widgets/ModalDialogTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Открыть диалог:

```lua
local modal = UIModal.Open({
    kind = "prompt",                    -- или "confirm"
    title = Wide("Введите имя"),
    message = Wide("Имя набора:"),
    value = Wide("Мой набор"),
    placeholder = Wide("Введите имя..."),
    confirmLabel = Wide("Сохранить"),
    cancelLabel = Wide("Отмена"),
    onConfirm = function(modal, text)
        if isEmpty(text) then
            UIModal.SetError(modal, Wide("Имя не может быть пустым"))
            return false                -- оставить модалку открытой
        end
    end,
    onCancel = function(modal) end,
})
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIModal.Open(opts)` | Открыть диалог; возвращает handle или `nil` |
| `UIModal.Close(modal)` | Закрыть без вызова `onCancel` |
| `UIModal.IsOpen(modal)` | Открыт ли диалог |
| `UIModal.GetText(modal)` | `WString` из поля ввода (только prompt) |
| `UIModal.SetText(modal, value)` | Заменить текст поля |
| `UIModal.SetError(modal, value)` | Показать/скрыть (`nil`) строку ошибки |
| `UIModal.SetTitle(modal, value)` | Заменить заголовок |

`opts`: `kind` (`prompt`/`confirm`), `title`, `message`, `value`, `placeholder`, `confirmLabel`, `cancelLabel`, `width`, `height`, `priority`, `name`, `onConfirm(modal, text)`, `onCancel(modal)`. `onConfirm` может вернуть `false`, чтобы оставить диалог открытым.

## Что заменить при копировании

- **Группу шаблонов:** `UIRefModal`.
- **Имена/приоритет:** `name`, `priority` (если в аддоне уже есть свои модалки с близким приоритетом).
- **Кнопки/поле:** стили и размеры берутся из `TextButton` и `Input`; менять их лучше в соответствующих модулях.

## Ограничения

- Один активный диалог; очередь модалок не поддерживается.
- В confirm-режиме нет Enter/Esc и фокуса.
- Нет клика по фону для закрытия.
- Нет встроенной анимации появления.
- Кнопка подтверждения всегда в стиле `selected`; для «опасного» подтверждения можно после `Open` заменить стиль кнопки через `UITextButton.SetDanger(...)` (доступ к кнопке в helper не экспортирован — при необходимости добавьте поле `confirmButton` в возвращаемый handle).
