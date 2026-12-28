# ProgressBar

Горизонтальная полоса прогресса в стиле витрины: подпись и значение над шкалой, трек на `UiInsetBg`, цветное заполнение по статусу и плавное изменение ширины.

![preview](preview.png)

## Размеры и устройство

- Корень: ширина **360 px** по умолчанию (минимум 120), высота **56 px**, фон отсутствует, `TransparentInput = true` — полоса не перехватывает мышь.
- Подпись: `AllodsSystem` 14 px, `0xffe8f6ff`, с обводкой `0x05080c`, слева (`x = 0`, `y = 0`, высота 22, ширина `width - 86`).
- Значение: `AllodsSystem` 14 px, `0xffffdc7a`, с обводкой, справа (`x = width - 80`, ширина 80, высота 22).
- Трек: `x = 0`, `y = 28`, ширина `width`, высота **28 px**, фон `UiInsetBg.(WidgetLayerTiledTexture)`.
- Заполнение: панель внутри трека с отступом **3 px** по краям (`x = 3`, `y = 31`, высота **22 px**), ширина считается как `floor((width - 6) * percent + 0.5)`.
- Цвета заполнения:
  - `info` — `0xff58c8ea` (голубой);
  - `success` — `0xff6fd98a` (зелёный);
  - `warning` — `0xffe6b85c` (жёлтый);
  - `danger` — `0xffe06c75` (красный; `error` — синоним `danger`).
- `disabled`: трек и заполнение затемняются через `SetFade(0.4)`, подпись и значение перекрашиваются в `0xff7f95aa`.

## Поведение

- `value` ограничивается диапазоном `min..max` (по умолчанию `0..100`), `percent = (value - min) / (max - min)`.
- По умолчанию справа показывается процент (`65%`). Если задать `showPercent = false`, выводится `value` с `decimals` знаками после запятой и суффиксом `suffix` (например, `120 / 200`). Своя функция `format(value, percent, entry)` может вернуть любую строку.
- Плавное обновление: при `animate = true` (по умолчанию) и `animateMs = 180` мс ширина заполнения меняется через `PlayResizeEffect` с `EA_MONOTONOUS_INCREASE`. Если эффект недоступен, ширина выставляется сразу.
- `SetValue(root, value)` использует настройку `animate`; `SetValue(root, value, false)` обновляет мгновенно, `SetValue(root, value, true)` — плавно.
- Смена статуса (`SetStatus`) переключает активное заполнение; при смене цвета ширина выставляется сразу для нового заполнения.
- `onChange(root, value, percent)` вызывается из `SetValue`, если значение или процент изменились.

## Состав модуля

```text
Modules/ProgressBar/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Textures/
│   ├── UiInsetBg.*
│   ├── ProgressFillInfoBg.(WidgetLayerSimpleTexture).xdb
│   ├── ProgressFillSuccessBg.(WidgetLayerSimpleTexture).xdb
│   ├── ProgressFillWarningBg.(WidgetLayerSimpleTexture).xdb
│   └── ProgressFillDangerBg.(WidgetLayerSimpleTexture).xdb
└── Widgets/
    ├── ProgressRoot.(WidgetPanel).xdb
    ├── ProgressLabel.(WidgetTextView).xdb
    ├── ProgressValue.(WidgetTextView).xdb
    ├── ProgressTrack.(WidgetPanel).xdb
    ├── ProgressFillInfo.(WidgetPanel).xdb
    ├── ProgressFillSuccess.(WidgetPanel).xdb
    ├── ProgressFillWarning.(WidgetPanel).xdb
    ├── ProgressFillDanger.(WidgetPanel).xdb
    ├── ProgressBarTemplates.(UIRelatedWidgets).xdb
    ├── ProgressLabelFormat.txt
    └── ProgressValueFormat.txt
```

## Как подключить

1. Скопировать `Modules/ProgressBar`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefProgressBar</groupName>
        <widgets href="Modules/ProgressBar/Widgets/ProgressBarTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать полосу и обновлять её:

```lua
local loadBar = UIProgressBar.Create(parent, "LoadProgress", 16, 16, 360, {
    label = Wide("Загрузка"),
    value = 65,
    min = 0, max = 100,
    status = "info",         -- info | success | warning | danger
    animate = true,
    animateMs = 180,
    onChange = function(root, value, percent)
        -- value = 65, percent = 0.65
    end,
})

UIProgressBar.SetValue(loadBar, 80)          -- плавно
UIProgressBar.SetStatus(loadBar, "success")
UIProgressBar.SetLabel(loadBar, Wide("Готово"))
UIProgressBar.SetEnabled(loadBar, false)

local hpBar = UIProgressBar.Create(parent, "HealthBar", 16, 84, 360, {
    label = Wide("Здоровье"),
    min = 0, max = 200, value = 120,
    showPercent = false,
    suffix = " / 200",
    status = "danger",
})
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UIProgressBar.Create(parent, name, x, y, width, opts)` | Создать полосу. `opts`: `label`, `value`, `min`, `max`, `status`, `disabled`, `showValue`, `showPercent`, `decimals`, `suffix`, `format`, `animate`, `animateMs`, `priority`, `onChange` |
| `UIProgressBar.SetValue(root, value, animate)` | Установить значение; `animate` переопределяет настройку на один вызов |
| `UIProgressBar.GetValue(root)` / `GetPercent(root)` / `GetRange(root)` | Текущее значение, доля `0..1` и диапазон |
| `UIProgressBar.SetRange(root, min, max)` | Изменить диапазон, сохранив значение в новых границах |
| `UIProgressBar.SetLabel(root, text)` | Заменить подпись |
| `UIProgressBar.SetSuffix(root, suffix)` | Заменить суффикс значения (когда `showPercent = false`) |
| `UIProgressBar.SetStatus(root, status)` | Переключить цвет заполнения |
| `UIProgressBar.SetEnabled(root, enabled)` / `IsEnabled(root)` | Затемнить/вернуть полосу |
| `UIProgressBar.Refresh(root)` | Переприменить форматы, текст и ширину заполнения |
| `UIProgressBar.Destroy(root)` | Удалить полосу |

`showValue = false` скрывает правый текст и растягивает подпись на всю ширину.

## Что заменить при копировании

- **Группу:** `UIRefProgressBar`.
- **Текстуры:** `ProgressFill*Bg` — цвета статусов; `UiInsetBg` — фон трека.
- **Форматы:** `ProgressLabelFormat.txt`, `ProgressValueFormat.txt` и константы `*_FORMAT` / `*_DISABLED_FORMAT` в `example.lua`.
- **Реакции:** модуль не использует реакции и не перехватывает ввод.

## Ограничения

- Только горизонтальная шкала; вертикального режима нет.
- Нет неопределённого состояния (бегущая полоса/спиннер), делений, порогов и подписей внутри трека.
- Нет интерактивности: клик по шкале не меняет значение, колесо и клавиатура не обрабатываются.
- При смене статуса цвет заполнения меняется без плавного перехода; анимируется только ширина.
- Значение и процент в подписи обновляются сразу, без промежуточной анимации чисел.
- `PlayResizeEffect` анимирует только ширину дочерней панели заполнения; если родительский виджет скрыт или удалён во время анимации, эффект просто пропадает.
