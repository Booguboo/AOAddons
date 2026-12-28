# AnnouncementOverlay

Объявление поверх игры по центру сверху в стиле BossMarkersV1: полупрозрачная карточка 560 px с цветным верхним акцентом, крупным цветным заголовком 26 px и цветным пояснением 14 px. Цвет текста зависит от типа (`info / success / warning / danger`). Поддерживает FIFO-очередь и автоскрытие.

![preview](preview.png)

## Размеры и устройство

- Карточка: ширина **560 px** по умолчанию, полупрозрачный фон `AnnouncementBg` (`UiPanelBg` с тонировкой `0x99ffffff`, около 60% непрозрачности), скруглённые края.
- Высота рассчитывается автоматически:
  - заголовок + сообщение — **88 px**; если сообщение длиннее 60 символов — **110 px**;
  - только заголовок — **62 px**;
  - только сообщение — **60 px**;
  - можно задать `height` вручную (минимум 48).
- Акцент: горизонтальная линия **48×2 px** по центру сверху (`x = (width - 48) / 2`, `y = 5`):
  - `info` — `0xff58c8ea` (голубой);
  - `success` — `0xff6fd98a` (зелёный);
  - `warning` — `0xffe6b85c` (янтарный, тип по умолчанию);
  - `danger` — `0xffe06c75` (красный; `error` — алиас `danger`).
- Заголовок: `AllodsSystem` **26 px**, цвет по типу, по центру, область `width - 48`:
  - `info` — `0xff58c8ea`;
  - `success` — `0xff6fd98a`;
  - `warning` — `0xffe6b85c`;
  - `danger` — `0xffe06c75`.
  При наличии сообщения `y = 13`, высота 36.
- Сообщение: `AllodsSystem` **14 px**, светлый оттенок цвета типа, по центру, многострочное с переносом; при наличии заголовка `y = 50`, высота `height - 62`:
  - `info` — `0xffb9ebf7`;
  - `success` — `0xffbff0cc`;
  - `warning` — `0xfff0d9a6`;
  - `danger` — `0xfff2b8be`.
- Если заголовка нет, сообщение занимает `y = 8`, высота `height - 16`; если нет сообщения, заголовок занимает `y = 10`, высота `height - 20`.
- Обводка текста: у заголовка и сообщения включена тёмная обводка `outline="1" outlinecolor="0xff05080c"` (цвет задаётся константой `OUTLINE_COLOR` в helper-скрипте).
- Цвета текста выставляются helper-скриптом через `SetFormat` по типу объявления; статические форматы `AnnouncementTitleFormat.txt` / `AnnouncementMessageFormat.txt` содержат размеры, шрифт и обводку по умолчанию.
- Позиция по умолчанию: `top-center`, отступ от верхнего края **36 px**, координата `x` центрируется по ширине экрана.

## Поведение

- `UIAnnouncement.Show(opts)`:
  - если активного объявления нет — показывает новое;
  - если есть — ставит новое в конец FIFO-очереди;
  - `queue = false` — заменяет текущее (его `onHide` получает `replace`), очищает очередь и показывает новое сразу.
- После `duration` (мс, по умолчанию **3500**) объявление скрывается, и показывается следующее из очереди. `duration = 0` — держать до `Dismiss()` / `Show(..., queue=false)` / `Clear()`.
- `onShow(root)` вызывается после показа объявления (включая элементы, дошедшие до очереди).
- `onHide(root, reason)` вызывается при скрытии; `reason`: `timeout`, `dismiss`, `replace`, `clear`.
- `Dismiss(reason)` скрывает текущее и показывает следующее из очереди.
- `Clear(silent)` очищает очередь и скрывает текущее; `silent = true` — без `onHide`.
- `Count()` возвращает количество активных и ожидающих объявлений, `IsActive()` — есть ли активное.
- `Configure` задаёт `anchor` (`top-center`, `center`, `bottom-center`; `top` = `top-center`), `margin` и `width` новых объявлений; активное объявление перепозиционируется.
- `Refresh()` пересчитывает раскладку активного объявления (например, после смены разрешения).

## Состав модуля

```text
Modules/AnnouncementOverlay/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── AnnouncementBg.(WidgetLayerTiledTexture).xdb
│   ├── AnnouncementAccentInfoBg.(WidgetLayerSimpleTexture).xdb
│   ├── AnnouncementAccentSuccessBg.(WidgetLayerSimpleTexture).xdb
│   ├── AnnouncementAccentWarningBg.(WidgetLayerSimpleTexture).xdb
│   └── AnnouncementAccentDangerBg.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── AnnouncementCard.(WidgetPanel).xdb
    ├── AnnouncementAccentInfo.(WidgetPanel).xdb
    ├── AnnouncementAccentSuccess.(WidgetPanel).xdb
    ├── AnnouncementAccentWarning.(WidgetPanel).xdb
    ├── AnnouncementAccentDanger.(WidgetPanel).xdb
    ├── AnnouncementTitle.(WidgetTextView).xdb
    ├── AnnouncementMessage.(WidgetTextView).xdb
    ├── AnnouncementTemplates.(UIRelatedWidgets).xdb
    ├── AnnouncementTitleFormat.txt
    └── AnnouncementMessageFormat.txt
```

## Как подключить

1. Скопировать `Modules/AnnouncementOverlay`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefAnnouncement</groupName>
        <widgets href="Modules/AnnouncementOverlay/Widgets/AnnouncementTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Настроить и показать объявление:

```lua
UIAnnouncement.Configure({ anchor = "top-center", margin = 36, width = 560 })

UIAnnouncement.Show({
    kind = "danger", -- info | success | warning | danger
    title = Wide("Опасность"),
    message = Wide("Лужа под ногами — отойдите!"),
    duration = 3500,
    onShow = function(root) end,
    onHide = function(root, reason) end,
})

-- Второе объявление встанет в очередь и появится после первого:
UIAnnouncement.Show({
    kind = "warning",
    title = Wide("Внимание"),
    message = Wide("Скоро появится механика: волна."),
    duration = 2000,
})
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIAnnouncement.Show(opts)` | Показать объявление или добавить в очередь; возвращает `true` при успехе |
| `UIAnnouncement.Dismiss(reason)` | Скрыть текущее и показать следующее из очереди |
| `UIAnnouncement.Clear(silent)` | Очистить очередь и скрыть текущее |
| `UIAnnouncement.Configure(opts)` | `anchor`, `margin`, `width` |
| `UIAnnouncement.GetConfig()` | Копия текущих настроек |
| `UIAnnouncement.Count()` | Активные + ожидающие объявления |
| `UIAnnouncement.IsActive()` | Есть ли активное объявление |
| `UIAnnouncement.Refresh()` | Пересчитать раскладку активного объявления |

`opts` для `Show`: `kind`, `title`, `message`, `duration`, `queue`, `width`, `height`, `name`, `priority`, `onShow`, `onHide`.

## Что заменить при копировании

- **Группу:** `UIRefAnnouncement`.
- **Цвета акцентов, текста и обводки:** `AnnouncementAccent*Bg`, таблица `KIND_COLORS` и константа `OUTLINE_COLOR` в helper-скрипте, константы `TITLE_FONT_SIZE` / `MESSAGE_FONT_SIZE`.
- **Приоритет:** `900` (выше Toast `850` и окна витрины).
- **Тексты форматов:** `AnnouncementTitleFormat.txt`, `AnnouncementMessageFormat.txt` (размеры 26/14 px и обводка; цвета по типу задаёт helper).

## Ограничения

- Единовременно показывается только одно объявление; стек из нескольких карточек не поддерживается.
- Нет кнопки закрытия и прогресс-бара таймера — только автоскрытие или API.
- Нет анимаций появления/исчезновения, паузы таймера и звука.
- Нет отмены отдельного элемента очереди: `Dismiss` снимает текущее, `Clear` очищает всё.
- Нет иконок и произвольного HTML в тексте; перенос сообщения рассчитывается по ширине карточки, при длинном тексте увеличьте `height` (цвета текста и обводка фиксированы по типу объявления).
- `width` из `Configure` применяется к новым объявлениям; у активного меняется только позиция.
