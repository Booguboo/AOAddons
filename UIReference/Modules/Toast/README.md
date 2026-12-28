# Toast

Всплывающие уведомления в стиле BossMarkersV1: стек карточек в углу экрана, цветной акцент по типу (`info / success / warning / error`), цветной текст с обводкой по типу, кнопка закрытия и автоскрытие по таймеру.

![preview](preview.png)

## Размеры и устройство

- Карточка: ширина **340 px** по умолчанию, высота рассчитывается:
  - с заголовком и сообщением — **90 px**; если сообщение длиннее 36 символов — **114 px**;
  - только с заголовком — **58 px**;
  - только с сообщением — **58 px**;
  - можно задать `height` вручную (минимум 48).
- Фон: полупрозрачный `ToastBg` (`UiPanelBg` с тонировкой `0x99ffffff`, около 60% непрозрачности), скруглённые края.
- Акцент слева: **3 px**, `x = 6`, `y = 10`, высота `height - 20`:
  - `info` — `0xff58c8ea` (голубой);
  - `success` — `0xff6fd98a` (зелёный);
  - `warning` — `0xffe6b85c` (янтарный);
  - `error` — `0xffe06c75` (красный).
- Заголовок: `AllodsSystem` **26 px**, `x = 18`, `y = 10`, высота 36, цвет по типу:
  - `info` — `0xff58c8ea`;
  - `success` — `0xff6fd98a`;
  - `warning` — `0xffe6b85c`;
  - `error` — `0xffe06c75`.
- Сообщение: `AllodsSystem` **14 px**, `x = 18`, `y = 48`, цвет — светлый оттенок цвета типа:
  - `info` — `0xffb9ebf7`;
  - `success` — `0xffbff0cc`;
  - `warning` — `0xfff0d9a6`;
  - `error` — `0xfff2b8be`.
  Многострочное с переносом; если заголовка нет, сообщение занимает `y = 10` и высоту `height - 20`.
- Обводка текста: у заголовка и сообщения включена тёмная обводка `outline="1" outlinecolor="0xff05080c"` (константа `OUTLINE_COLOR` в helper-скрипте).
- Цвета текста и обводка задаются helper-скриптом через `SetFormat`; статические форматы `ToastTitleFormat.txt` / `ToastMessageFormat.txt` содержат шрифт, размеры и обводку по умолчанию.
- Кнопка закрытия: **24×24** в правом верхнем углу (`x = width - 32`, `y = 6`), глиф `X`, под ним постоянная линия **16×2** `ToastCloseAccentBg` `0xffff4a4a` (`x = 4`, `y = 21`); фон кнопки: idle прозрачный, hover `0x1fffffff`, pressed `0x30ffffff`.
- Стек по умолчанию: правый верхний угол, отступ от края **16 px**, зазор **8 px**. Новые уведомления встают сверху, остальные сдвигаются ниже. При закрытии любого тоста стек пересобирается.

## Поведение

- `UIToast.Show(opts)` создаёт карточку и возвращает её корневой виджет.
- `kind` переключает цвет акцента, цвет текста и шаблон (`ToastAccentInfo/Success/Warning/Error`); неизвестный тип становится `info`.
- `title` и `message` необязательны, но обычно передаётся хотя бы сообщение.
- `duration` — время до автоскрытия в миллисекундах (по умолчанию **5000**). `0` — не закрывать по таймеру (sticky).
- `closable = false` убирает кнопку `X`.
- Закрытие по таймеру, кнопке `X` или через API вызывает `onClose(root, reason)`, где `reason`: `timeout`, `close`, `dismiss`, `clear`.
- `UIToast.Configure` задаёт якорь (`top-right`, `top-left`, `bottom-right`, `bottom-left`), отступ, зазор и ширину новых тостов; существующие тосты пересчитывают позиции.
- `UIToast.Dismiss(root)` закрывает один тост, `UIToast.Clear(silent)` — все; `silent = true` не вызывает `onClose`.

## Состав модуля

```text
Modules/Toast/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── ToastBg.(WidgetLayerTiledTexture).xdb
│   ├── ToastAccentInfoBg.(WidgetLayerSimpleTexture).xdb
│   ├── ToastAccentSuccessBg.(WidgetLayerSimpleTexture).xdb
│   ├── ToastAccentWarningBg.(WidgetLayerSimpleTexture).xdb
│   ├── ToastAccentErrorBg.(WidgetLayerSimpleTexture).xdb
│   ├── ToastCloseIdle.(WidgetLayerSimpleTexture).xdb
│   ├── ToastCloseHover.(WidgetLayerSimpleTexture).xdb
│   ├── ToastClosePressed.(WidgetLayerSimpleTexture).xdb
│   └── ToastCloseAccentBg.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── ToastCard.(WidgetPanel).xdb
    ├── ToastAccentInfo.(WidgetPanel).xdb
    ├── ToastAccentSuccess.(WidgetPanel).xdb
    ├── ToastAccentWarning.(WidgetPanel).xdb
    ├── ToastAccentError.(WidgetPanel).xdb
    ├── ToastTitle.(WidgetTextView).xdb
    ├── ToastMessage.(WidgetTextView).xdb
    ├── ToastCloseGlyph.(WidgetTextView).xdb
    ├── ToastCloseAccent.(WidgetPanel).xdb
    ├── ToastCloseButton.(WidgetButton).xdb
    ├── ToastTemplates.(UIRelatedWidgets).xdb
    ├── ToastTitleFormat.txt
    ├── ToastMessageFormat.txt
    └── ToastCloseGlyphFormat.txt
```

## Как подключить

1. Скопировать `Modules/Toast`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefToast</groupName>
        <widgets href="Modules/Toast/Widgets/ToastTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Настроить стек и показать уведомление:

```lua
UIToast.Configure({ anchor = "top-right", margin = 16, gap = 8, width = 340 })

local toast = UIToast.Show({
    kind = "success", -- info | success | warning | error
    title = Wide("Сохранено"),
    message = Wide("Набор меток «Рейд» сохранён."),
    duration = 5000,  -- мс; 0 = не закрывать по таймеру
    closable = true,
    onClose = function(root, reason)
        -- reason: close | timeout | dismiss | clear
    end,
})

UIToast.Dismiss(toast)
UIToast.Clear()
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIToast.Show(opts)` | Показать уведомление; возвращает корневой виджет |
| `UIToast.Dismiss(root, reason)` | Закрыть одно уведомление |
| `UIToast.Clear(silent)` | Закрыть все; `silent = true` — без `onClose` |
| `UIToast.Configure(opts)` | `anchor`, `margin`, `gap`, `width` |
| `UIToast.GetConfig()` | Копия текущих настроек стека |
| `UIToast.Count()` | Количество активных уведомлений |
| `UIToast.Refresh()` | Пересчитать раскладку стека |

`opts` для `Show`: `kind`, `title`, `message`, `duration`, `closable`, `width`, `height`, `closeGlyph`, `name`, `priority`, `onClose`.

## Что заменить при копировании

- **Группу:** `UIRefToast`.
- **Реакцию кнопки закрытия:** `ui_toast_close_click`.
- **Цвета акцентов:** `ToastAccent*Bg` и шаблоны `ToastAccentInfo/Success/Warning/Error`.
- **Фон карточки:** `ToastBg` (`0x99ffffff`).
- **Цвета текста, обводка и размеры шрифта:** таблица `KIND_COLORS`, константы `OUTLINE_COLOR`, `TITLE_FONT_SIZE`, `MESSAGE_FONT_SIZE` в helper-скрипте и форматы `ToastTitleFormat.txt` / `ToastMessageFormat.txt`.
- **Цвет линии под `X`:** `ToastCloseAccentBg` (`0xffff4a4a`).
- **Приоритет:** `850` (выше HUD `550`, лаунчера `600`, QuickMenu `700`).

## Ограничения

- Нет действия по клику на само уведомление (`onClick`) — только закрытие.
- Нет иконок слева и полосы прогресса таймера.
- Нет анимации появления/исчезновения и паузы таймера при наведении.
- Нет ограничения на длину стека (`maxVisible`) — вызывающий код сам решает, сколько тостов показывать.
- Поддерживаются четыре угловых якоря; произвольные координаты и перетаскивание не предусмотрены.
- Текст сообщения не разбирает HTML-разметку и переносится по ширине; при длинном тексте увеличьте `height` вручную.
