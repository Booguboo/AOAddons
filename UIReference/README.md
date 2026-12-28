# UIReference

Витрина и исходники эталонных UI-модулей для аддонов Allods Online. Это **не библиотека и не фреймворк**: каждый модуль самодостаточен, его можно скопировать в свой аддон без установки других аддонов и без общего runtime.

Стиль и размеры берутся из существующих аддонов (в первую очередь BossMarkersV1). Витрина нужна, чтобы посмотреть модули в игре, проверить состояния и взять готовые файлы.

## Запуск витрины

1. Скопировать папку `UIReference` в `Mods/Addons/`.
2. Перезайти в игру или перезагрузить UI.
3. В левом верхнем углу появится кнопка-шестерёнка (лаунчер). Она открывает окно `UIReference` с витриной.

Внутри окна:

- кнопка `RU` / `EN` переключает язык заголовка, подсказки, подписей и кнопок действий;
- `X` закрывает окно, шестерёнка открывает его снова;
- окно перетаскивается за шапку, позиция запоминается через LibDnD;
- окно разделено на вкладки `Кнопки` (`IconButton32`, `TextButton`, `ModalDialog`, `TrackerHud`, `Dropdown`), `Поля` (`Checkbox`, `Input`, `ContextMenu`, `Toast`, `AnnouncementOverlay`), `Радио` (`RadioGroup`), `Поиск` (`SearchField`), `Списки` (`List`, `MasterDetail`, `Accordion`), `Настройки` (`SettingsForm`), `Таймеры` (`TimerBars`), `Слайдеры` (`Slider`), `Прогресс` (`ProgressBar`), `Значки` (`Badge`) и `Подсказки` (`Tooltip`); Enter/Esc в полях, выбор строк и кнопки пишут в лог;
- слева сверху расположена полупрозрачная HUD-панель `Сводка фарма` с двумя строками, кнопкой `Сбросить` и сворачиванием по шеврону;
- слева снизу расположена кнопка `T` — открывает трекер `TrackerHud` с балансом, событием, ежедневной/еженедельной строками и прогрессом; при закрытой панели рядом показывается текст-напоминание, кнопка перетаскивается через LibDnD;
- справа расположена кнопка `M` — открывает Quick Menu 6×3: слоты 1, 5, 9 активны, клик переключает слоты, `Save`/`Share` пишут в лог, `...` открывает окно.

Demo-код находится в `Scripts/Main.lua`, `Scripts/LibDnD.lua` и `Widgets/Demo*` — его копировать не нужно.

## Модули

| Модуль | Статус | Что показывает |
|---|---|---|
| [IconButton32](Modules/IconButton32/README.md) | готов | Квадратная кнопка 32×32: normal / hover / pressed / selected / disabled, иконка или короткий текст с оптическим центрированием |
| [Accordion](Modules/Accordion/README.md) | готов | Стопка карточек: шапка 36 px с иконкой-шевроном, тело `UiPanelBg`, пересчёт позиций при раскрытии |
| [Hud](Modules/Hud/README.md) | готов | HUD-панель 330 px: полупрозрачный корпус, плоская шапка 36 px, шеврон-сворачивание до 46 px, тело со слотами, drag через LibDnD |
| [SettingsForm](Modules/SettingsForm/README.md) | готов | Форма настроек 812 px: секции 36 px с акцентом, строки 44 px (toggle/input), статус и кнопки «Сбросить»/«Сохранить»; зависит от `Checkbox`, `Input`, `TextButton` |
| [Toast](Modules/Toast/README.md) | готов | Всплывающие уведомления 340×90 px: полупрозрачный фон, info/success/warning/error, цветной текст 26/14 px с обводкой, стек в углу, таймер, кнопка X |
| [AnnouncementOverlay](Modules/AnnouncementOverlay/README.md) | готов | Объявление по центру сверху 560 px: полупрозрачный фон, цветной текст 26/14 px, верхний акцент, FIFO-очередь, автоскрытие |
| [TrackerHud](Modules/TrackerHud/README.md) | готов | Трекер в духе IrkallaFarmer: кнопка `T` 32×32 + панель 380×168 (баланс, событие, daily/weekly, прогресс, сброс) + капсула-напоминание 320×32 рядом с кнопкой при свёрнутой панели; drag через LibDnD |
| [TimerBars](Modules/TimerBars/README.md) | готов | Вертикальный стек таймер-полос 360×42: иконка каста 24×24, название, время, прогресс, цвета info/success/warning/danger, сортировка по остатку, автотик 100 мс, красное время в последние 5 с |
| [Slider](Modules/Slider/README.md) | готов | Числовой слайдер 360×52: подпись + значение, `WidgetDiscreteSlider`, min/max/step, суффикс, decimals, disabled, `onChange` |
| [ProgressBar](Modules/ProgressBar/README.md) | готов | Полоса прогресса 360×56: подпись + значение, трек `UiInsetBg` 28 px, заполнение 22 px, статусы info/success/warning/danger, плавная анимация ширины, disabled, `showPercent` / `format` |
| [Badge](Modules/Badge/README.md) | готов | Значок-счётчик/точка/метка: плашка 18 px или точка 10×10, статусы neutral/info/success/warning/danger, cap `99+`, привязка к углам виджета (`Attach`) или ручные координаты, click-through |
| [Dropdown](Modules/Dropdown/README.md) | готов | Выпадающий список 280×32: поле `UiInsetBg` + popup 28 px, hover/selected/disabled, placeholder, `onChange`, переворот вверх у края |
| [Tooltip](Modules/Tooltip/README.md) | готов | Подсказка у якоря: кнопка «?» 20×20 или прозрачная зона, popup 280 px с заголовком и многострочным текстом, задержка 350 мс, стороны top/bottom/left/right, переворот и clamp |
| [MasterDetail](Modules/MasterDetail/README.md) | готов | Список слева + inset-детали справа: выбор, заголовок, описание, кнопки действий |
| [List](Modules/List/README.md) | готов | Прокручиваемый список: строки 32 px, hover/selected, одиночный выбор, скроллбар |
| [ModalDialog](Modules/ModalDialog/README.md) | готов | Модалка 520 px: затемнение, заголовок, сообщение, prompt с Input и ошибкой, confirm, кнопки TextButton |
| [Input](Modules/Input/README.md) | готов | Поле ввода 32 px: UiInsetBg + WidgetEditLine, плейсхолдер, фокус, Enter/Esc, disabled |
| [Checkbox](Modules/Checkbox/README.md) | готов | Чекбокс 16×16: off/on, hover, disabled, авто-переключение по клику |
| [RadioGroup](Modules/RadioGroup/README.md) | готов | Вертикальные радиокнопки 16×16: строки 32 px, hover/selected/disabled-подсветка, одиночный выбор, `onChange`, `SetSelected` / `SetOptionLabel` / `SetEnabled` |
| [SearchField](Modules/SearchField/README.md) | готов | Поле поиска 280×32: `UiInsetBg`, лупа 16×16, плейсхолдер, кнопка очистки `X`, акцент фокуса, disabled, `onChange`/`onSubmit`/`onClear`/`onEscape`/`onFocus` |
| [ContextMenu](Modules/ContextMenu/README.md) | готов | Меню действий: панель 190 px, строки 30 px, hover/disabled, позиционирование у якоря/края экрана |
| [Tabs](Modules/Tabs/README.md) | готов | Сегментная полоса вкладок 36 px на всю ширину: без зазоров и отступов, активная — заливка + голубая линия; слот содержимого с y = 44 |
| [TextButton](Modules/TextButton/README.md) | готов | Текстовая кнопка 32 px: normal / hover / pressed / selected / danger / disabled, ширина от 88 px |
| [Window](Modules/Window/README.md) | готов | Окно 860×560: шапка, заголовок, язык, закрытие, перетаскивание, слот содержимого |
| [QuickMenu](Modules/QuickMenu/README.md) | готов | Кнопка `M` + якорное меню 6×3 со слотами 40×40, активными краями и кнопками действий |

## Структура

```text
UIReference/
├── AddonDesc.(UIAddon).xdb    # только витрина
├── Scripts/Main.lua           # только витрина
├── Scripts/LibDnD.lua         # LibDnD для витрины и модулей с перетаскиванием
├── Widgets/Demo*              # только витрина
├── Textures/                  # фон панели витрины
└── Modules/
    └── <Module>/
        ├── README.md          # описание, размеры, состояния, ограничения
        ├── preview.png        # как выглядит
        ├── Scripts/           # минимальный helper/пример поведения
        ├── Textures/          # собственные текстуры модуля
        └── Widgets/           # .xdb, .txt-форматы, группа шаблонов
```

Правила модулей:

- нет общего Lua-кода между модулями;
- нет зависимостей от BooAddonsCore;
- текстуры и форматы лежат внутри модуля, ссылки относительные;
- все `.txt` (форматы текста, `name.txt`, `desc.txt`) — в UTF-16LE с BOM; `.xdb` и Lua — в UTF-8;
- имена реакций и групп задокументированы в README модуля;
- каждый модуль проверяется на витрине в игре.

## Журнал

События витрины пишутся в `Personal/Logs/mods.txt` с префиксом `UIReference`.
