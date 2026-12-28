# Window

Окно в стиле BossMarkersV1: тёмная панель, верхняя inset-шапка, заголовок, переключатель языка, кнопка закрытия и слот для содержимого. Перетаскивается за шапку.

![preview](preview.png)

## Размер и устройство

Базовый размер — **860×560**, как у главного окна BossMarkersV1. Helper умеет пересобирать раскладку под другую ширину/высоту (минимум 420×260).

| Часть | Размер | Позиция относительно окна |
|---|---|---|
| `WindowHeader` | `(width - 8) × 36` | `(4, 6)` — плоская полоса `WindowHeaderBg`, почти во всю ширину окна |
| `WindowTitle` | `(width - 280) × 28` | `(18, 10)` |
| `WindowLanguageButton` | `28 × 36` | `(width - 66, 6)` — текст `RU/EN`, без подложки; постоянная голубая линия 16 px снизу по центру; hover — яркий текст |
| `WindowCloseButton` | `32 × 36` | `(width - 36, 6)` — у самого правого края; постоянная красная линия 16 px снизу по центру; hover — яркий текст |
| `WindowContent` | `(width - 16) × (height - 50)` | `(8, 42)` — выровнен по краям inset-шапки, внутри рамки окна; снизу 8 px |

Слот содержимого начинается сразу под шапкой (`y=42`) и выровнен с ней по краям: `x=8`, ширина `width-16`, снизу отступ 8 px. Так вкладки и страницы остаются внутри рамки окна. Отступы для контента (например, 16 px) добавляет уже сам контент.

Внешний вид:

- фон окна — `UiPanelBg` из BossMarkersV1;
- шапка — плоская полоса `WindowHeaderBg` (`0xe61b232d`), без скруглённой inset-подложки;
- кнопки языка и закрытия — вариант Underline: без подложек в обычном состоянии, приглушённый текст `0xff9fb4c8`; снизу постоянно видны короткие линии 2 px по ширине текста (`0xff58c8ea` — 16 px под языком, `0xffff4a4a` — 16 px под `X`); при наведении текст становится ярким `0xffe8f6ff`, при нажатии добавляется лёгкая заливка `0x14ffffff`;
- заголовок — `AllodsSystem` 16 px, цвет `0xffd6f4ff`;
- подписи кнопок — `AllodsSystem` 13 px, цвет `0xffe8f6ff`, отдельные `WidgetTextView` с оптическим сдвигом вниз на 2 px;
- `X` в кнопке закрытия дополнительно сдвинут на 1 px вправо.

## Поведение

- **Перетаскивание:** `LibDnD.Init(window, header, dragKey, true)`. Позиция сохраняется в конфиг LibDnD по ключу `dragKey`; для каждого окна нужен свой ключ.
- **Закрытие:** нажатие на `X` вызывает `onClose(window)`. Если callback не задан — окно скрывается. В `onClose` можно сохранить настройки и вызвать `UIWindow.Hide(window)`.
- **Язык:** нажатие на кнопку языка вызывает `onToggleLanguage(window)`. Модуль не хранит язык и не переводит тексты — это делает аддон.
- **Заголовок и подпись языка:** меняются через `UIWindow.SetTitle` и `UIWindow.SetLanguageLabel`.
- **Содержимое:** любой виджет добавляется в `UIWindow.GetContent(window)`; координаты детей считаются от левого верхнего угла слота.
- **Повторное открытие:** после скрытия окно остаётся в памяти, `UIWindow.Show` / `UIWindow.Toggle` возвращают его на экран.

## Зависимости

- **LibDnD** — глобальная таблица `DnD`. Копируется один раз на аддон (например, `BossMarkersV1/Scripts/LibDnD.lua`). В витрине лежит в `UIReference/Scripts/LibDnD.lua` и загружается до модулей.
- Без LibDnD окно создаётся и работает, но не перетаскивается (в лог пишется предупреждение).

## Состав модуля

```text
Modules/Window/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── WindowHeaderBg.(WidgetLayerSimpleTexture).xdb
│   ├── WindowUnderlineIdle.(WidgetLayerSimpleTexture).xdb
│   ├── WindowUnderlinePressed.(WidgetLayerSimpleTexture).xdb
│   ├── WindowAccentCyan.(WidgetLayerSimpleTexture).xdb
│   ├── WindowAccentRed.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── Window.(WidgetPanel).xdb
    ├── WindowHeader.(WidgetPanel).xdb
    ├── WindowTitle.(WidgetTextView).xdb
    ├── WindowCloseButton.(WidgetButton).xdb
    ├── WindowCloseTextActive.(WidgetTextView).xdb
    ├── WindowCloseAccent.(WidgetPanel).xdb
    ├── WindowLanguageTextActive.(WidgetTextView).xdb
    ├── WindowLanguageAccent.(WidgetPanel).xdb
    ├── WindowCloseText.(WidgetTextView).xdb
    ├── WindowContent.(WidgetPanel).xdb
    ├── WindowTemplates.(UIRelatedWidgets).xdb
    ├── WindowTitleFormat.txt
```

## Как подключить

1. Скопировать `Modules/Window` в аддон и подключить `Scripts/example.lua`.
2. Убедиться, что `LibDnD.lua` загружается раньше `example.lua`.
3. Зарегистрировать группу шаблонов:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefWindow</groupName>
        <widgets href="Modules/Window/Widgets/WindowTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

4. Создать окно:

```lua
local window = UIWindow.Create({
    title = Wide("Мой аддон"),
    languageLabel = "RU",
    dragKey = "MyAddon.MainWindow", -- уникальный ключ для каждого окна
    onClose = function(w)
        UIWindow.Hide(w)
    end,
    onToggleLanguage = function(w)
        language = language == "ru" and "en" or "ru"
        UIWindow.SetTitle(w, Wide(L.T[language].windowTitle))
        UIWindow.SetLanguageLabel(w, language == "ru" and "RU" or "EN")
    end,
})

local content = UIWindow.GetContent(window)
-- parent:AddChild(myWidget); затем SetPlacementPlain в координатах content
```

`Wide(...)` — существующий в аддоне конвертер UTF-8 → `WString` (в витрине он локальный, в BossMarkersV1 — `BMCommon.Wide`). `UIWindow.SetTitle` принимает готовый `WString` или обычную строку в системной кодировке.

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIWindow.Create(opts)` | Создать окно. `opts`: `title`, `languageLabel`, `width`, `height`, `x`, `y`, `dragKey`, `priority`, `name`, `onClose`, `onToggleLanguage` |
| `UIWindow.GetContent(window)` | Панель для дочерних виджетов |
| `UIWindow.SetTitle(window, text)` | Заголовок |
| `UIWindow.SetLanguageLabel(window, text)` | Текст на кнопке языка |
| `UIWindow.Show / Hide / Toggle / IsVisible` | Управление видимостью |
| `UIWindow.Destroy(window)` | Снять DnD и уничтожить окно |

## Что заменить при копировании

- **Реакции:** `ui_window_close_click` и `ui_window_language_click` лучше заменить на префикс аддона.
- **Группу шаблонов:** `UIRefWindow`.
- **Ключ перетаскивания:** `UIReference.MainWindow` из витрины; в аддоне — свой уникальный.
- **Логику языка:** модуль только сообщает о клике; хранение выбранного языка и переводы остаются на аддоне.

## Кодировка

Все `.txt` (форматы и `*.txt` имён/описаний) — в **UTF-16LE с BOM**, `.xdb` и Lua — в UTF-8. Формат в UTF-8 не отображается в игре.

## Ограничения

- Размер задаётся при создании; интерактивного ресайза нет.
- Окно не модальное: фон под ним не затемняется и не блокируется вне области окна.
- Нет горячей клавиши Esc и автофокуса.
- Тексты кнопок фиксированные (`X` и подпись языка); локализация заголовка и подписи — на стороне аддона.