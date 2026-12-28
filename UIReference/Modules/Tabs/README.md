# Tabs

Сегментная панель вкладок в стиле BossMarkersV1: полоса `TabsBarBg` (`0xe61b232d`) на всю ширину, вкладки без зазоров, активная вкладка — заливка + голубая линия снизу + яркий текст.

![preview](preview.png)

## Внешний вид

- Полоса вкладок: высота **36 px**, фон `TabsBarBg` (`0xe61b232d`, плоская тёмная полоса без скруглений), ширина = ширине блока.
- Вкладки: высота **36 px**, `y = 0`, без зазоров и отступов по краям; ширина каждой = ширина блока / число вкладок (последняя добирает остаток пикселей).
- Неактивная вкладка: едва заметная подложка `TabIdle` `0x08ffffff`, приглушённый текст `0xff9fb4c8`.
- Наведение: подложка `TabHover` `0x1fffffff`.
- Нажатие: подложка `TabPressed` `0x30ffffff`.
- Активная: заливка `TabSelected` `0x553b4d60`, нижняя линия 2 px `TabAccent` `0xff58c8ea`, текст `0xffe8f6ff`.
- Слот содержимого начинается с `y = 44` (36 + 8), как и раньше; его размер `width × (height - 44)`.

Модуль самодостаточен: своих зависимостей от `TextButton` больше нет.

## Поведение

- Клик по вкладке выбирает её, переключает визуал (вариант 0/1 + текстовый слой + линия), скрывает старую страницу и показывает новую, вызывает `onChange(id, tab, tabsWidget)`.
- Страница — любой виджет, созданный как ребёнок `UITabs.GetContent(tabs)`; координаты относительны слота содержимого.
- `UITabs.SetPage(tabs, id, page)` регистрирует страницу; если `id` совпадает с активной вкладкой, она сразу показывается.
- `UITabs.SetSelected(tabs, id, true)` переключает вкладку без вызова `onChange`.
- `UITabs.SetTabLabel` меняет подпись вкладки (оба текстовых слоя).
- `UITabs.SetTabs(tabs, defs, opts)` пересоздаёт ряд вкладок; выбранная вкладка сохраняется, если её `id` остался.

## Состав модуля

```text
Modules/Tabs/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── TabsBarBg.(WidgetLayerSimpleTexture).xdb
│   ├── TabIdle.(WidgetLayerSimpleTexture).xdb
│   ├── TabHover.(WidgetLayerSimpleTexture).xdb
│   ├── TabPressed.(WidgetLayerSimpleTexture).xdb
│   ├── TabSelected.(WidgetLayerSimpleTexture).xdb
│   └── TabAccent.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── TabsRoot.(WidgetPanel).xdb
    ├── TabsBar.(WidgetPanel).xdb
    ├── TabsContent.(WidgetPanel).xdb
    ├── TabButton.(WidgetButton).xdb
    ├── TabButtonText.(WidgetTextView).xdb
    ├── TabButtonTextActive.(WidgetTextView).xdb
    ├── TabButtonAccent.(WidgetPanel).xdb
    ├── TabsTemplates.(UIRelatedWidgets).xdb
    ├── TabButtonTextFormat.txt
    └── TabButtonTextActiveFormat.txt
```

## Как подключить

1. Скопировать `Modules/Tabs`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefTabs</groupName>
        <widgets href="Modules/Tabs/Widgets/TabsTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать вкладки и страницы:

```lua
local tabs = UITabs.Create(parent, "MyTabs", 0, 0, 828, 492, {
    tabs = {
        { id = "buttons", label = Wide("Кнопки") },
        { id = "fields",  label = Wide("Поля") },
        { id = "lists",   label = Wide("Списки") },
    },
    selectedId = "buttons",
    onChange = function(id, tab, tabsWidget) end,
})

local content = UITabs.GetContent(tabs)
local pageA = CreatePage(content) -- ваш виджет-страница 828x448 с parent = content
local pageB = CreatePage(content)
UITabs.SetPage(tabs, "buttons", pageA)
UITabs.SetPage(tabs, "fields", pageB)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UITabs.Create(parent, name, x, y, width, height, opts)` | Создать вкладки. `opts`: `tabs` (`{ id, label }`), `selectedId`, `tabWidth`, `onChange`, `pages` |
| `UITabs.SetTabs(tabs, defs, opts)` | Пересоздать вкладки |
| `UITabs.SetSelected(tabs, id, silent)` | Выбрать вкладку; `silent` — без `onChange` |
| `UITabs.GetSelected(tabs)` | `id` активной вкладки |
| `UITabs.GetContent(tabs)` | Панель-слот для страниц |
| `UITabs.SetPage(tabs, id, page)` | Привязать страницу к вкладке |
| `UITabs.GetPage(tabs, id)` | Виджет страницы |
| `UITabs.GetTab(tabs, id)` | Запись вкладки (`id`, `label`, `button`, `width`) |
| `UITabs.SetTabLabel(tabs, id, label)` | Заменить подпись |
| `UITabs.Destroy(tabs)` | Удалить страницы, вкладки и контейнер |

## Что заменить при копировании

- **Группу:** `UIRefTabs`.
- **Реакцию:** `ui_tabs_click`.
- **Цвета состояний:** слои `TabIdle` / `TabHover` / `TabPressed` / `TabSelected` / `TabAccent` в `Modules/Tabs/Textures`.

## Ограничения

- Вкладки в один ряд; переноса и горизонтальной прокрутки нет.
- Страницы не скроллируются автоматически; размер и раскладку задаёт аддон.
- Нет анимации переключения и закрытия вкладок.
- При изменении ширины блока ширина вкладок не пересчитывается — вызовите `SetTabs` или пересоздайте блок.
