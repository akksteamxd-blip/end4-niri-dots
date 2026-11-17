# end4-niri dots

Готовый набор конфигов: **end4 / illogical-impulse**, портированный на **niri**,
с настоящим размытием под виджетами (ext-background-effect), «куки»-часами на
рабочем столе и слайдерами прозрачности/размытия в меню виджетов.

Это не самостоятельный дистрибутив — это конфиги поверх [end-4/dots-hyprland]
(illogical-impulse). Скрипт установки ставит зависимости и создаёт python-venv,
который использует оболочка.

## Что внутри

```
config/quickshell/end4-niri/        сама оболочка (quickshell)
config/niri-end4/                   конфиг композитора niri (включая cfg/end4-*.kdl)
config/illogical-impulse-niri/      настройки оболочки (config.json и т.п.)
local/bin/end4-niri*                скрипты запуска/патча/биндов
python/requirements.txt             пакеты для python-venv оболочки
wayland-sessions/niri-end4.desktop  запись сессии для меню входа
install.sh / uninstall.sh           установка и откат
deps-arch.txt                       список зависимостей для Arch
```

## Требования

* Arch-based система (CachyOS / EndeavourOS / Manjaro / сам Arch).
* Уже установленный и работающий **niri**.
* Форк **quickshell** от end-4 (`illogical-impulse-quickshell-git`) — обычный
  quickshell из репозитория может не подойти.
* `yay` (для AUR) и `uv` (для python-venv) — установщик их использует.

## Установка

```bash
git clone https://github.com/akksteamxd-blip/end4-niri-dots ~/end4-niri-dots
cd ~/end4-niri-dots
./install.sh --deps            # поставит пакеты и создаст venv (долго, нужен sudo)
```

Без автоустановки пакетов:

```bash
./install.sh                   # только разложить конфиги
# зависимости затем поставь вручную из deps-arch.txt:
yay -S --needed $(grep -v '^#' deps-arch.txt | grep -v '^$' | tr '\n' ' ')
```

Файл сессии по умолчанию кладётся в `~/.local/share/wayland-sessions/`.
Если твой display manager читает только `/usr/share` (например, GDM):

```bash
./install.sh --system          # положит /usr/share/wayland-sessions (через sudo)
```

После установки **перезайди в сессию** и выбери **«Niri + end4»** в меню входа.
Запустить вручную:

```bash
env NIRI_CONFIG=$HOME/.config/niri-end4/config.kdl niri-session
```

## После первого входа

* **Монитор:** открой `~/.config/niri-end4/cfg/display.kdl` и подставь своё
  имя выхода (`niri msg outputs`), разрешение и масштаб.
* **Клавиши:** см. `~/.config/niri-end4/cfg/end4-binds.kdl` и `keybinds.kdl`.
* **Обои/тема:** настраиваются прямо в оболочке (ПКМ по рабочему столу / настройки).
* **Размытие виджетов:** ПКМ по рабочему столу → *Widgets* → ползунки
  *Blur widgets* (глобальный blur niri) и *Transparency*. Значение blur пишется
  в `~/.config/niri-end4/cfg/end4-widget-blur.kdl` и niri перезагружает конфиг.
* **Ключи/токены:** хранятся в системном keyring (`secret-tool`), не в файлах.

Если оболочка не появилась:

```bash
qs -c end4-niri log            # живой лог
niri validate -c ~/.config/niri-end4/config.kdl   # проверка конфига niri
```

## Откат

```bash
./uninstall.sh
```

Скрипт восстановит последний бэкап из
`~/.local/state/end4-niri-dots-backup/` (создаётся при установке).

## Заметки

* Пути в `*.kdl` и `config.json` относительные (`$HOME`), кроме
  `wayland-sessions/niri-end4.desktop`, куда установщик подставляет твой `$HOME`.
* `config/illogical-impulse-niri/config.json` — снимок настроек автора; оболочка
  перезапишет нужные поля при работе.
* Скриншоты и `.git` из upstream-репозитория в пакет не входят.

## Благодарности

* [@end-4](https://github.com/end-4) — оригинальный illogical-impulse.
* [@pctrade](https://github.com/pctrade) — форк end4-pC.
