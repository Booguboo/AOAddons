# List

Прокручиваемый список в стиле BossMarkersV1: `WidgetScrollableContainer` со штатным скроллбаром и строки 32 px с hover и выбранным состоянием.

![preview](preview.png)

## Размеры и устройство

- Строка: высота **32 px**, ширина = ширина контейнера минус 14 px (резерв под скроллбар).
- Текст строки: отступ 12 px слева/справа, `AllodsSystem` 13 px, `0xffe8f6ff`, вертикально по центру (сдвиг +1 px).
- Фон строки: `UiButtonNormal` / `UiButtonHoverMuted` / `UiButtonPressed` / `UiButtonDisabled`; выбранная строка — вариант 1 с `UiButtonSelected` (голубая рамка).
- Контейнер: `WidgetScrollableContainer`, вертикальная раскладка `T2B`, интервал 2 px, встроенный скроллбар 12 px (`ScrollBar`, кнопки и ползунок — из BossMarkersV1).
- Скроллбар автоматически показывается при переполнении (`GetMaxContainerOffset() > 0.5`) и скрывается, если все строки помещаются.

## Поведение

- Клик по строке выбирает её (вариант 1), снимает выделение с предыдущей и вызывает `onSelect(id, item, rowWidget, listWidget)`.
- Повторный клик по уже выбранной строке ничего не меняет и колбэк не вызывает.
- `SetItems` пересоздаёт строки; если выбранный `id` остался в новом списке, выделение сохраняется, колбэк не вызывается.
- `SetSelected(list, id, silent)` выбирает строку программно; при `silent ~= true` вызывает `onSelect`.
- Колесо мыши и скроллбар работают штатными средствами `WidgetScrollableContainer`.

## Состав модуля

```text
Modules/List/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Assets/UI/ScrollBar/Textures/...   # текстуры скроллбара BossMarkersV1
├── Textures/
│   ├── UiButtonNormal.*
│   ├── UiButtonHover.*
│   ├── UiButtonPressed.*
│   ├── UiButtonSelected.*
│   ├── UiButtonDisabled.(WidgetLayerTiledTexture).xdb
│   └── UiButtonHoverMuted.(WidgetLayerTiledTexture).xdb
└── Widgets/
    ├── Scroll.(WidgetScrollableContainer).xdb
    ├── ListRow.(WidgetButton).xdb
    ├── ListRowText.(WidgetTextView).xdb
    ├── ListTemplates.(UIRelatedWidgets).xdb
    ├── ListRowTextFormat.txt
    └── Scroll/
        ├── Border.(WidgetPanel).xdb
        ├── ScrollBar.(WidgetGlideScrollBar).xdb
        ├── Slider.(WidgetGlideSlider).xdb
        ├── SliderButton.(WidgetButton).xdb
        ├── DecButton.(WidgetButton).xdb
        └── IncButton.(WidgetButton).xdb
```

Папку `Assets` нужно копировать целиком: `Widgets/Scroll/ScrollBar` ссылается на `../../Assets/UI/ScrollBar/Textures/...`.

## Как подключить

1. Скопировать `Modules/List` целиком (включая `Widgets/Scroll` и `Assets`).
2. Подключить `Scripts/example.lua`.
3. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefList</groupName>
        <widgets href="Modules/List/Widgets/ListTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

4. Создать список:

```lua
local list = UIList.Create(panel, "MyList", 16, 58, 344, 160, {
    items = {
        { id = "a", label = Wide("Первый"), data = { ... } },
        { id = "b", label = Wide("Второй") },
    },
    selectedId = "a",
    onSelect = function(id, item, rowWidget, listWidget) end,
})
UIList.SetSelected(list, "b")
UIList.SetSelected(list, "b", true)  -- без onSelect
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIList.Create(parent, name, x, y, width, height, opts)` | Создать список. `opts`: `items`, `selectedId`, `onSelect` |
| `UIList.SetItems(list, items, opts)` | Заменить строки; `opts.selectedId` — что выбрать |
| `UIList.Clear(list)` | Удалить все строки |
| `UIList.SetSelected(list, id, silent)` | Выбрать строку (или снять при `nil`) |
| `UIList.GetSelected(list)` | `id` выбранной строки |
| `UIList.GetSelectedItem(list)` | Таблица `{ id, label, data }` |
| `UIList.GetItems(list)` | Копия массива элементов |
| `UIList.BindSelect(list, callback)` | Заменить обработчик выбора |
| `UIList.Refresh(list)` | Пересчитать раскладку и видимость скроллбара |
| `UIList.Destroy(list)` | Удалить строки и контейнер |

Элемент списка: `{ id, label, data }`; `id` приводится к строке, `label` — строка или `WString`.

## Что заменить при копировании

- **Реакцию:** `ui_list_row_click` — добавить префикс аддона.
- **Группу:** `UIRefList`.
- **Ширину:** строки считаются от ширины, переданной в `Create`; при изменении размера контейнера вызовите `SetItems` или создайте список заново.

## Ограничения

- Нет виртуализации: все строки создаются сразу (для сотен элементов используйте свой repeater/порционирование).
- Только одиночный выбор; мультивыбора и чекбоксов в строке нет.
- Нет заголовков групп, иконок и дополнительных колонок — строку можно расширить своим шаблоном `ListRow`.
- Нет пустого состояния: добавьте заглушку отдельным `WidgetTextView` поверх списка.
- Перетаскивание элементов и изменение ширины на лету не предусмотрены.
