# MasterDetail

Композитный модуль «список слева — детали справа» в стиле BossMarkersV1: прокручиваемый список, inset-панель с заголовком и описанием выбранного элемента, ряд кнопок действий.

![preview](preview.png)

## Зависимости

- **List** (`UIList`, группа `UIRefList`) — список слева;
- **TextButton** (`UITextButton`, группа `UIRefTextButton`) — кнопки действий.

Свои шаблоны: `MasterDetailPanel` (корень с фоном `UiPanelBg`), `MasterDetailTitle`, `MasterDetailDetailPanel` (`UiInsetBg`), `MasterDetailDetailTitle`, `MasterDetailDetailBody` (группа `UIRefMasterDetail`).

## Размеры и раскладка

По умолчанию **404×150**, но ширина/высота настраиваются в `Create`.

- Заголовок: `(16, 8)`, высота 24, 16 px `0xffd6f4ff`.
- Контент: `y = 36`, высота = `height - 48` (для 150 — 102), нижний отступ 12.
- Список слева: ширина по умолчанию `42%` от `width - 42` (для 404 — 152), отступ 16.
- Правая панель: `x = 16 + leftWidth + 10`, ширина = остаток до правого отступа 16 (для 404 — 210), высота контента; фон `UiInsetBg`.
- Внутри деталей: заголовок `(10, 6)` 13 px `0xffd6f4ff`; описание `(10, 28)` 12 px `0xffe8f6ff`, перенос строк, высота = `detailHeight - 28 - 40`; кнопки — внизу `y = detailHeight - 6 - 32`, высота 32.

## Поведение

- Выбор строки в списке обновляет заголовок и описание справа и вызывает `onSelect(id, item, root)`.
- Если ничего не выбрано: заголовок пустой, в описании `emptyText`, кнопки действий disabled.
- Кнопка действия вызывает `def.onClick(def, item, root)` и `onAction(def, item, root)`; без выбранного элемента клики заблокированы.
- `SetItems` пересобирает список и сохраняет выбранный `id`, если он остался в новом списке; детали обновляются под новый язык/данные. `onSelect` при этом не вызывается.
- `SetSelected(root, id, true)` — выбрать без вызова `onSelect`; `SetSelected(root, nil)` снимает выбор.
- Несколько кнопок действий располагаются в ряд с зазором 8; ширина по умолчанию делится поровну, можно задать `def.width`.

## Состав модуля

```text
Modules/MasterDetail/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiPanelBg.*
│   └── UiInsetBg.*
└── Widgets/
    ├── MasterDetailPanel.(WidgetPanel).xdb
    ├── MasterDetailTitle.(WidgetTextView).xdb
    ├── MasterDetailDetailPanel.(WidgetPanel).xdb
    ├── MasterDetailDetailTitle.(WidgetTextView).xdb
    ├── MasterDetailDetailBody.(WidgetTextView).xdb
    ├── MasterDetailTemplates.(UIRelatedWidgets).xdb
    ├── MasterDetailTitleFormat.txt
    ├── MasterDetailDetailTitleFormat.txt
    └── MasterDetailDetailBodyFormat.txt
```

## Как подключить

1. Подключить модули `List` и `TextButton` (скрипты + группы + `Assets` списка).
2. Скопировать `Modules/MasterDetail`, подключить `Scripts/example.lua`, зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefMasterDetail</groupName>
        <widgets href="Modules/MasterDetail/Widgets/MasterDetailTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать блок:

```lua
local md = UIMasterDetail.Create(parent, "MyMasterDetail", 16, 326, 404, 150, {
    title = Wide("Наборы"),
    emptyText = Wide("Выберите элемент"),
    items = {
        { id = "a", label = Wide("Набор 1"), title = Wide("Сохранённый набор 1"), description = Wide("Описание") },
    },
    selectedId = "a",
    onSelect = function(id, item, root) end,
    actions = {
        { id = "open", label = Wide("Открыть"), width = 96, onClick = function(action, item, root) end },
    },
})
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIMasterDetail.Create(parent, name, x, y, width, height, opts)` | Создать блок. `opts`: `title`, `items`, `selectedId`, `emptyText`, `leftWidth`, `actions`, `onSelect`, `onAction` |
| `UIMasterDetail.SetItems(root, items, opts)` | Заменить элементы (`opts.selectedId` — выбрать явно) |
| `UIMasterDetail.SetSelected(root, id, silent)` | Выбрать элемент или снять выбор (`nil`) |
| `UIMasterDetail.GetSelected(root)` | `id` выбранного |
| `UIMasterDetail.GetSelectedItem(root)` | Таблица элемента |
| `UIMasterDetail.GetList(root)` / `GetDetailPanel(root)` | Доступ к дочерним виджетам |
| `UIMasterDetail.RefreshDetail(root)` | Перерисовать детали по текущему языку/данным |
| `UIMasterDetail.SetActionLabel(root, index, label)` | Заменить подпись кнопки действия |
| `UIMasterDetail.Destroy(root)` | Удалить список и панель |

Элемент: `{ id, label, title, description, data }`; `label` идёт в строку списка, `title`/`description` — в детали.

## Что заменить при копировании

- **Группу:** `UIRefMasterDetail`.
- **Ширину списка:** `opts.leftWidth` или формула по умолчанию.
- **Реакции:** используются реакции `List` (`ui_list_row_click`) и `TextButton` (`ui_text_button_click`) — меняйте их в базовых модулях.

## Ограничения

- Один список и одна панель деталей; вложенных деревьев и вкладок нет.
- Строка списка не содержит иконок/чекбоксов — при необходимости расширьте `ListRow`.
- Нет анимации смены деталей и пустого состояния в виде отдельной картинки (только текст).
- Ширина списка фиксируется при создании; при ресайзе контейнера пересоздавайте блок или вызывайте `Create` заново.
