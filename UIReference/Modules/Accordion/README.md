# Accordion

Стопка раскрывающихся карточек в стиле BossMarkersV1: плоская шапка 36 px с иконкой-шевроном, тело на `UiPanelBg` задаваемой высоты, автоматический пересчёт положения карточек при раскрытии.

![preview](preview.png)

## Размеры и устройство

- Шапка: высота **36 px**, плоский фон `AccordionHeaderIdle` `0xe61b232d`, hover `0xe6242d39`, нажатие `0xe6101720`.
- Заголовок: слева, отступ 12 px, `AllodsSystem` 13 px, `0xffe8f6ff`, по центру высоты.
- Тело: панель `UiPanelBg`, высота задаётся для каждой карточки `bodyHeight` (по умолчанию 70, минимум 24).
- Зазор между карточками: 6 px.
- Корневой контейнер прозрачный; высота пересчитывается автоматически под текущее состояние карточек.

## Поведение

- Клик по шапке переключает карточку (`Toggle`), вызывает `card.onToggle(card, expanded, root)` и `opts.onToggle(id, expanded, card, root)`.
- При раскрытии/сворачивании все карточки ниже сдвигаются; тело скрывается/показывается, иконка меняется с «вправо» на «вниз».
- `opts.single = true` — одновременно раскрыта только одна карточка (остальные сворачиваются без вызова их callback).
- `SetExpanded(root, id, expanded, true)` — без вызова callback.
- `GetBody(root, id)` возвращает панель тела; в неё добавляются любые дочерние виджеты (координаты относительны тела).
- `SetTitle` меняет заголовок; `Refresh` пересчитывает раскладку.

## Состав модуля

```text
Modules/Accordion/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   ├── ChevronDownNormal.*
│   ├── ChevronRightNormal.*
│   ├── AccordionHeaderIdle.(WidgetLayerSimpleTexture).xdb
│   ├── AccordionHeaderHover.(WidgetLayerSimpleTexture).xdb
│   └── AccordionHeaderPressed.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── AccordionRoot.(WidgetPanel).xdb
    ├── AccordionHeader.(WidgetButton).xdb
    ├── AccordionHeaderTitle.(WidgetTextView).xdb
    ├── AccordionExpandIcon.(WidgetPanel).xdb
    ├── AccordionCollapseIcon.(WidgetPanel).xdb
    ├── AccordionBody.(WidgetPanel).xdb
    ├── AccordionTemplates.(UIRelatedWidgets).xdb
    ├── AccordionHeaderTitleFormat.txt
```

## Как подключить

1. Скопировать `Modules/Accordion`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefAccordion</groupName>
        <widgets href="Modules/Accordion/Widgets/AccordionTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать и наполнить:

```lua
local acc = UIAccordion.Create(parent, "MyAccordion", 16, 182, 812, {
    single = false,
    cards = {
        { id = "notify", title = Wide("Уведомления"), bodyHeight = 70, expanded = true },
        { id = "sound",  title = Wide("Звук"), bodyHeight = 44 },
    },
    onToggle = function(id, expanded, card, root) end,
})

local body = UIAccordion.GetBody(acc, "notify")
-- добавить в body текст, чекбоксы и т.п.
UIAccordion.SetExpanded(acc, "sound", true)
UIAccordion.SetTitle(acc, "notify", Wide("Новый заголовок"))
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIAccordion.Create(parent, name, x, y, width, opts)` | Создать аккордеон. `opts`: `cards`, `single`, `onToggle` |
| `UIAccordion.GetBody(root, id)` | Панель тела карточки |
| `UIAccordion.SetExpanded(root, id, expanded, silent)` | Раскрыть/свернуть |
| `UIAccordion.Toggle(root, id)` | Переключить |
| `UIAccordion.IsExpanded(root, id)` | Состояние карточки |
| `UIAccordion.SetTitle(root, id, title)` | Заменить заголовок |
| `UIAccordion.Refresh(root)` | Пересчитать раскладку |
| `UIAccordion.Destroy(root)` | Удалить аккордеон |

Карточка: `{ id, title, bodyHeight, expanded, onToggle }`.

## Что заменить при копировании

- **Группу:** `UIRefAccordion`.
- **Реакцию:** `ui_accordion_header_click`.
- **Цвета шапки:** `AccordionHeaderIdle/Hover/Pressed`.

## Ограничения

- Нет анимации раскрытия — высота меняется мгновенно.
- Нет вложенных аккордеонов и встроенной иконки слева от заголовка (индикатор только `+`/`-` справа).
- Высота тела фиксированная (`bodyHeight`), автоподбора по содержимому нет.
- При изменении ширины после создания заголовки и тела не пересчитываются автоматически — вызовите `Refresh` после изменения `width` (сейчас ширина хранится в helper и не имеет отдельного сеттера).
