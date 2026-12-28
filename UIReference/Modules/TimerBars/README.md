# TimerBars

Вертикальный стек таймер-полос для механик босса и событий: иконка каста (например, из книжки заклинаний), название, оставшееся время, прогресс-бар, цвет по типу, сортировка по остатку, автотик и колбэк истечения.

![preview](preview.png)

## Размеры и устройство

- Корень: прозрачный контейнер шириной **360 px** по умолчанию (минимум 220), высота считается автоматически по количеству строк; при нуле таймеров скрывается.
- Строка: ширина равна ширине корня, высота **42 px**, зазор между строками **4 px**.
- Фон строки: `TimerRowBg` (`UiPanelBg` с тонировкой `0x99ffffff`), скруглённые края.
- Иконка каста: слот **24×24** (`TimerIcon`, `x = 12`, `y = 5`), текстура задаётся через `opts.icon` или `opts.spellId` (иконка умения через `spellLib.GetIcon`); если иконки нет, слот скрыт.
- Заголовок: `AllodsSystem` 14 px, `0xffe8f6ff`, с обводкой `0x05080c`, `y = 5`, высота 22; при наличии иконки `x = 44`, без иконки `x = 14`; ширина = `timeX - 4 - x`.
- Время: `AllodsSystem` 14 px, справа (`x = width - 82`, `y = 5`, ширина 68, высота 22), цвет по типу/срочности, с обводкой.
  - `>= 60 s` — формат `M:SS` (например, `0:58`);
  - `< 60 s` — формат `SS.s` с одним знаком (например, `7.4`).
- Прогресс-бар: дорожка `x = 12`, `y = 32`, ширина `width - 26`, высота **4 px**, цвет `0x33ffffff`; заполнение шириной `remaining / duration × trackWidth` цветом типа.
- Цвета типов (`kind`):
  - `info` — `0xff58c8ea` (голубой);
  - `success` — `0xff6fd98a` (зелёный);
  - `warning` — `0xffe6b85c` (янтарный);
  - `danger` — `0xffe06c75` (красный; `error` — алиас `danger`).
- Срочность: если `remaining <= urgent` (по умолчанию **5000 мс**, `0` отключает), время окрашивается в `0xffff8a7a` независимо от типа.

## Поведение

- Таймеры обновляются по `common.GetAbsTimeMs()` в цикле `common.DelayedCall` с шагом `tick` (по умолчанию **100 мс**, минимум 50).
- `sort = true` (по умолчанию) — строки сортируются по возрастанию `remaining` (ближайшее истекает сверху); при равенстве — по порядку добавления. `sort = false` сохраняет порядок добавления.
- При достижении `remaining <= 0` строка удаляется, корень пересчитывается, вызывается `onExpire(id, info)` с `{ id, label, duration, remaining = 0, kind }`.
- Если после истечения таймеров не осталось, цикл тика останавливается и корень скрывается; при добавлении нового таймера снова показывается и запускается.
- `AddTimer` с уже существующим `id` заменяет старый таймер без вызова `onExpire`.
- `SetPaused(root, true)` замораживает отсчёт, останавливает цикл тика и запоминает позиции; `SetPaused(root, false)` продолжает с того же места.
- `UpdateTimer` позволяет менять `label/title`, `kind`, `duration`, `remaining`, `onExpire`, `icon`/`spellId` на лету (сбрасывает `lastUpdate`, чтобы не было скачка).
- Иконка: `icon = <TextureId>` (например, `spellLib.GetIcon(spellId)` или текстура из группы аддона), либо `spellId = <id>` (helper сам вызовет `spellLib.GetIcon`). `icon = false` / `spellId = false` убирает иконку и возвращает заголовок к `x = 14`. Если `SetBackgroundTexture` не сработал, слот скрывается и заголовок тоже сдвигается влево.
- `Clear` удаляет все строки без `onExpire`; `RemoveTimer` удаляет одну строку без `onExpire`.

## Состав модуля

```text
Modules/TimerBars/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── TimerRowBg.(WidgetLayerTiledTexture).xdb
│   ├── TimerIconBg.(WidgetLayerSimpleTexture).xdb
│   ├── TimerTrackBg.(WidgetLayerSimpleTexture).xdb
│   ├── TimerFillInfoBg.(WidgetLayerSimpleTexture).xdb
│   ├── TimerFillSuccessBg.(WidgetLayerSimpleTexture).xdb
│   ├── TimerFillWarningBg.(WidgetLayerSimpleTexture).xdb
│   └── TimerFillDangerBg.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── TimerRoot.(WidgetPanel).xdb
    ├── TimerRow.(WidgetPanel).xdb
    ├── TimerIcon.(WidgetPanel).xdb
    ├── TimerTitle.(WidgetTextView).xdb
    ├── TimerTime.(WidgetTextView).xdb
    ├── TimerTrack.(WidgetPanel).xdb
    ├── TimerFillInfo.(WidgetPanel).xdb
    ├── TimerFillSuccess.(WidgetPanel).xdb
    ├── TimerFillWarning.(WidgetPanel).xdb
    ├── TimerFillDanger.(WidgetPanel).xdb
    ├── TimerBarTemplates.(UIRelatedWidgets).xdb
    ├── TimerTitleFormat.txt
    └── TimerTimeFormat.txt
```

## Как подключить

1. Скопировать `Modules/TimerBars`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefTimerBars</groupName>
        <widgets href="Modules/TimerBars/Widgets/TimerBarTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать стек и добавить таймеры:

```lua
local bars = UITimerBars.Create(parent, "MyTimerBars", 16, 16, 360, {
    sort = true,
    tick = 100,     -- мс
    urgent = 5000,  -- мс; 0 = без красного времени
    priority = 560,
})

UITimerBars.AddTimer(bars, {
    id = "wave",
    label = Wide("Волна"),
    duration = 15000,
    kind = "warning", -- info | success | warning | danger
    icon = spellLib.GetIcon(spellId), -- или spellId = 12345, или icon = texture
    onExpire = function(id, timer)
        -- таймер истёк
    end,
})

UITimerBars.AddTimer(bars, {
    id = "puddle",
    label = Wide("Лужа под ногами"),
    duration = 8000,
    kind = "danger",
})

UITimerBars.UpdateTimer(bars, "wave", { label = Wide("Новая волна"), remaining = 8000, icon = false })
UITimerBars.SetPaused(bars, true)
UITimerBars.SetPaused(bars, false)
UITimerBars.RemoveTimer(bars, "puddle")
UITimerBars.Clear(bars)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UITimerBars.Create(parent, name, x, y, width, opts)` | Создать стек; возвращает корневой виджет. `opts`: `sort`, `tick`, `urgent`, `priority` |
| `UITimerBars.AddTimer(root, opts)` | Добавить таймер; возвращает `id` или `nil`. Поля: `id`, `label`/`title`, `duration`, `remaining`, `kind`, `icon`, `spellId`, `onExpire` |
| `UITimerBars.UpdateTimer(root, id, opts)` | Обновить поля таймера: `label`/`title`, `kind`, `duration`, `remaining`, `icon`, `spellId`, `onExpire` |
| `UITimerBars.RemoveTimer(root, id)` | Удалить таймер без `onExpire` |
| `UITimerBars.Clear(root)` | Удалить все таймеры |
| `UITimerBars.GetTimers(root)` | Копия списка `{ id, label, duration, remaining, kind }` |
| `UITimerBars.GetRemaining(root, id)` | Оставшееся время в мс или `nil` |
| `UITimerBars.Count(root)` | Количество таймеров |
| `UITimerBars.SetPaused(root, paused)` / `IsPaused(root)` | Пауза и её состояние |
| `UITimerBars.Update(root)` | Принудительно обновить отсчёт (например, вручную) |
| `UITimerBars.Refresh(root)` | Пересчитать раскладку и визуал |
| `UITimerBars.Destroy(root)` | Остановить тик и удалить стек |

## Что заменить при копировании

- **Группу:** `UIRefTimerBars`.
- **Цвета типов:** `KIND_COLORS` в helper-скрипте и текстуры `TimerFill*Bg`.
- **Цвет срочности:** `URGENT_COLOR` и порог `opts.urgent`.
- **Размеры/отступы:** константы `ROW_HEIGHT`, `ROW_GAP`, `ICON_*`, `TRACK_*`, `TITLE_*`, `TIME_*` в helper-скрипте.
- **Форматы текста:** `TimerTitleFormat.txt`, `TimerTimeFormat.txt` (размеры 14 px, обводка).

## Ограничения

- Ширина и высота строк фиксированы на уровне констант; нет ресайза и прокрутки.
- Нет звука, анимации появления и отдельных цветов прогресса кроме `kind`.
- Иконка всегда 24×24 слева; нет иконки справа, произвольного размера или отдельной иконки при отсутствии текстуры (слот просто скрывается).
- Нет индивидуальной паузы для отдельного таймера — пауза общая на весь стек.
- Нет сохранения таймеров между перезагрузками UI — данные живут только в рантайме.
- Формат времени фиксированный (`M:SS` / `SS.s`); при большом количестве строк (больше ~10) стек выходит за отведённую высоту, если не управлять `y`/родителем.
- Тик идёт по `DelayedCall`, а не по кадру: при `tick = 100` время обновляется шагами ~0.1 с.
