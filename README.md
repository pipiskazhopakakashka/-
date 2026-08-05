# 🎯 AIMHUB — универсальный aim-assist GUI для Roblox

Готовый скрипт для экзекуторов: **аимбот** (predict, sticky aim, smoothing, FOV) +
**20 easing-стилей** (15 стандартных + 5 кастомных, включая **Shizo**) +
**ESP** (боксы, трейсеры, HP-бары, имена, дистанция, Highlight).
GUI — тёмная стеклянная тема с SVG-иконками, которые сгенерированы и встроены прямо в скрипт.

> ⚠️ Скрипт предназначен для **тренировки на ботах** и приватных серверов.
> Использование против реальных игроков может нарушать правила игры — на своей ответственности.

---

## 🚀 Установка (запуск в экзекуторе)

Скопируй и вставь в экзекутор (Synapse X, Fluxus, Wave, Solara и т.п.):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/pipiskazhopakakashka/-/main/AimHub.lua"))()
```

Или скачай [`AimHub.lua`](AimHub.lua) и запусти через `loadfile`/loadstring из файла.

После запуска появится окно **AIMHUB** (перетаскивается за шапку). Иконки (лого, табы, фон)
автоматически распаковываются из встроенных PNG через `writefile` + `getcustomasset`
(если экзекутор их поддерживает — иначе GUI работает без картинок).

---

## 🎮 Вкладка AIM

| Настройка | Описание |
|---|---|
| **Enabled** | Включить аим |
| **Keybind** | Клавиша активации (по умолчанию **RMB** — удержание) |
| **Key Mode** | `Hold` (держать) / `Toggle` (переключатель) |
| **Aim Mode** | `Camera` (наводит камеру напрямую) / `Mouse` (двигает мышь через mousemoverel — для шутеров от 1-го лица) |
| **FOV Radius** | Радиус круга прицеливания (px) |
| **Show FOV Circle** | Показывать FOV-круг |
| **Smoothness** | 1–100, выше = плавнее/медленнее сведение |
| **Prediction** | 0–1 — упреждение цели по её скорости (predict) |
| **Sticky Aim** | Держать текущую цель, даже если другая ближе к центру |
| **Sticky FOV x** | Множитель FOV для удержания sticky-цели |
| **Hitpart** | Head / HumanoidRootPart / Torso / UpperTorso / Random |
| **Max Distance** | Дальность захвата |
| **Team Check** | Не аимить на тиммейтов |
| **Visible Check** | Не аимить через стены |
| **Extra Shake** | Дополнительная тряска камеры |
| **Mouse Sens** | Чувствительность в Mouse-режиме |

## 🌀 Вкладка EASING — 20 стилей

**15 стандартных:** Linear, Sine, Quadratic, Cubic, Quartic, Quintic, Exponential,
Circular, Smoothstep, Pulse, Spring, Back, Elastic, Bounce, Constant

**5 кастомных:**

| Стиль | Что делает |
|---|---|
| **Shizo** 🔥 | Камера **дёргается влево-вправо вокруг игрока** (частота = Shizo Speed), сходится к цели и после захвата продолжает приятно «плясать» вокруг неё — выстрелы всё равно попадают |
| **Jitter** | Мелкое случайное дрожание при сведении |
| **Wave** | Плавная синусоидальная качка слева-направо |
| **Spiral** | Круговой облёт цели с закруткой в точку |
| **Snap** | Почти мгновенный захват с микро-отскоком |

Плюс `Direction` (In / Out / InOut) и **живое превью кривой** прямо в GUI.

## 👁️ Вкладка ESP

- **Boxes** — рамки вокруг игроков
- **Tracers** — линии от низа экрана
- **Names / Health Bar / Distance** — имя, HP-бар, дистанция
- **Dim Behind Walls** — приглушать тех, кто за стеной (рейкаст)
- **Highlight (glow)** — свечение через стены (обычный Roblox-инстанс, работает везде)
- Цвета врагов/тимы/трейсеров — палитра свотчей

## 🎨 Вкладка Visuals

Акцентный цвет, масштаб GUI, прозрачность, ватермарка с FPS, фон-паттерн,
**сохранение/загрузка конфига** (`aimhub/config.json`), сброс и **Unload**.

---

## 🖼 SVG-ассеты

Иконки сгенерированы вручную как SVG и лежат в [`assets/svg`](assets/svg) (лого, табы, Shizo-молния, фон-паттерн и т.д.).
Превью всех иконок — [`assets/preview.html`](assets/preview.html).

PNG-версии (`assets/png`) встраиваются в `AimHub.lua` как base64 на этапе сборки:

```bash
npm install          # ставит sharp (только для сборки)
node tools/svg2png.js      # SVG -> PNG
python3 tools/build.py     # PNG (base64) + src/core.lua -> AimHub.lua
```

Исходник логики — [`src/core.lua`](src/core.lua), собирается в один файл `AimHub.lua`.

---

## 📁 Структура

```
├── AimHub.lua            # ← готовый single-file скрипт (запускать его)
├── src/core.lua          # исходник (логика + GUI)
├── assets/svg/           # сгенерированные SVG-иконки
├── assets/png/           # PNG (собираются в AimHub.lua)
├── assets/preview.html   # превью иконок
└── tools/                # svg2png.js + build.py
```

**v1.0.0** — аим (predict/sticky/smoothing), 20 easing (5 кастомных, Shizo), ESP, конфиг, SVG-иконки.
