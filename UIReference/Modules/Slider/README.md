# Slider

Числовой слайдер в стиле витрины: подпись слева, значение справа и горизонтальный `WidgetDiscreteSlider` под ними. Поддерживает `min/max/step`, суффикс, `decimals`, `disabled`, колбэк изменения и готовую тему ползунка внутри модуля.

![preview](preview.png)

## Устройство и размеры

- Корень: прозрачная панель шириной **360 px** по умолчанию (минимум 120), высота **52 px**.
- Подпись: `AllodsSystem` 14 px, `0xffe8f6ff` с обводкой `0x05080c`, слева (`x = 0`, `y = 0`, высота 22, ширина `width - 86`).
- Значение: `AllodsSystem` 14 px, `0xffffdc7a` с обводкой, справа (`x = width - 80`, шириной 80, высота 22).
- Контрол: `WidgetDiscreteSlider` (`x = 0`, `y = 28`, ширина `width`, высота 22), тема `Slider` и бегунок `SliderThumb` 22×22 лежат в `Assets/UI/Slider/Textures` и `Widgets/SliderThumb.(WidgetButton).xdb`.
- В `disabled`-состоянии контрол отключается и затемняется целиком (`SetFade(0.4)` — трек и бегунок), а подпись и значение тускнеют (`0xff7f95aa`).

## Поведение

- Значения квантуются по шагам: `steps` — число интервалов, `step = (max - min) / steps`; если задан `step` (по умолчанию 1), то `steps = floor((max - min) / step)`, значение = `min + step × pos` с ограничением по `max`.
- Позиция ползунка — целое `pos` от `0` до `steps`; при перетаскивании/клике срабатывает реакция `ui_slider_changed`, helper читает `GetPos()` и вызывает `onChange(root, value, pos)`.
- Программная установка `SetValue(root, value, silent)` пересчитывает `pos`, обновляет значение; при `silent = true` колбэк не вызывается.
- `SetRange(root, min, max, step)` меняет диапазон и шаг, пересчитывает `steps`, зажимает текущее значение.
- `SetEnabled(root, false)` отключает контрол, затемняет его через `SetFade(0.4)` и меняет формат текста; `IsEnabled` возвращает состояние.
- `SetLabel` меняет подпись, `SetSuffix` меняет суффикс значения (например, `%` или ` с`).
- Форматирование значения: `decimals` знаков после запятой (0–4), затем `suffix`; можно передать свою функцию `format(value, pos)`.

## Состав модуля

```text
Modules/Slider/
├── README.md
├── preview.png
├── Scripts/
│   └── example.lua
├── Assets/
│   └── UI/
│       └── Slider/
│           └── Textures/
│               ├── Slider.(UISingleTexture).xdb
│               ├── Slider.(UITexture).bin / .xdb
│               ├── Slider.(WidgetLayerTiledTexture).xdb
│               ├── ThumbNormal.*
│               ├── ThumbHover.*
│               └── ThumbPressed.*
└── Widgets/
    ├── SliderRoot.(WidgetPanel).xdb
    ├── SliderLabel.(WidgetTextView).xdb
    ├── SliderValue.(WidgetTextView).xdb
    ├── SliderThumb.(WidgetButton).xdb
    ├── SliderControlPrototype.(WidgetDiscreteSlider).xdb
    ├── SliderControl.(WidgetDiscreteSlider).xdb
    ├── SliderTemplates.(UIRelatedWidgets).xdb
    ├── SliderLabelFormat.txt
    └── SliderValueFormat.txt
```

## Как подключить

1. Скопировать `Modules/Slider`, подключить `Scripts/example.lua`.
2. Зарегистрировать группу:

```xml
<widgetGroups>
    <Item>
        <groupName>UIRefSlider</groupName>
        <widgets href="Modules/Slider/Widgets/SliderTemplates.(UIRelatedWidgets).xdb" />
    </Item>
</widgetGroups>
```

3. Создать слайдер:

```lua
local volume = UISlider.Create(parent, "VolumeSlider", 16, 16, 360, {
    label = Wide("Громкость"),
    min = 0, max = 100, step = 5, value = 65,
    suffix = "%",
    onChange = function(root, value, pos)
        -- value = 65, pos = 13
    end,
})

local delay = UISlider.Create(parent, "DelaySlider", 16, 76, 360, {
    label = Wide("Задержка"),
    min = 0, max = 5, step = 0.1, value = 1.5,
    decimals = 1, suffix = Wide(" с"),
})

UISlider.SetValue(volume, 80)
UISlider.SetEnabled(volume, false)
```

## API helper-скрипта

| Функция | Назначение |
|---|---|
| `UISlider.Create(parent, name, x, y, width, opts)` | Создать слайдер. `opts`: `label`, `min`, `max`, `step`, `steps`, `value`, `decimals`, `suffix`, `format`, `disabled`, `priority`, `onChange` |
| `UISlider.GetValue(root)` | Текущее значение |
| `UISlider.GetPos(root)` | Текущая позиция `pos` |
| `UISlider.GetRange(root)` | `{ min, max, step, steps }` |
| `UISlider.SetValue(root, value, silent)` | Установить значение; `silent = true` — без `onChange`; возвращает фактическое значение |
| `UISlider.SetRange(root, min, max, step)` | Изменить диапазон и шаг |
| `UISlider.SetLabel(root, text)` | Заменить подпись |
| `UISlider.SetSuffix(root, suffix)` | Заменить суффикс значения |
| `UISlider.SetEnabled(root, enabled)` / `IsEnabled(root)` | Включить/выключить |
| `UISlider.Refresh(root)` | Перечитать позицию/форматы/значение |
| `UISlider.Destroy(root)` | Удалить слайдер |

## Что заменить при копировании

- **Группу:** `UIRefSlider`.
- **Реакцию:** `ui_slider_changed`.
- **Тему слайдера:** файлы в `Assets/UI/Slider/Textures` и `Widgets/SliderThumb.(WidgetButton).xdb`.
- **Форматы текста и цвета:** `SliderLabelFormat.txt`, `SliderValueFormat.txt`, константы `LABEL_*_FORMAT` / `VALUE_*_FORMAT`.

## Ограничения

- Высота и внутренняя раскладка фиксированы (52 px: 22 px текст + 6 px зазор + 22 px контрол); нет вертикального слайдера и произвольного размещения подписи.
- Нет полей ввода числа рядом со слайдером и подписей min/max под шкалой.
- Нет отдельных кастомных текстур для disabled-состояния — используется тот же `SliderThumb`/трек, но контрол отключён и затемнён через `SetFade(0.4)`.
- Шаг задаёт дискретную сетку; при `step`, не делящем диапазон нацело, последнее значение может отличаться от `max` на остаток (для точного `max` используйте `steps`).
- Нет клавиатурного управления (стрелки/PageUp) — только мышь/перетаскивание средствами `WidgetDiscreteSlider`.
