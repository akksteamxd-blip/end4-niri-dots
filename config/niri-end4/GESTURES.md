# Тачскрин-жесты end4-niri (niri-tablet)

Реализовано через патч-серию **[niri-tablet](https://github.com/GGEZUS/niri-tablet)** —
niri v26.04 + патчи жестов тачскрина. Установлено вместо stock-niri:

- пакет: `niri-tablet 26.04.20.gef77de00-3` (проверка: `niri --version` → `26.04 (v26.04-modified)`)
- в `/etc/pacman.conf` добавлен `IgnorePkg = niri` (иначе `pacman -Syu` вернёт stock-niri)
- исходники/пакет: `~/dotfiles/niri-tablet` (обновление: `~/dotfiles/niri-tablet/update-niri-tablet.sh`)
- бэкап pacman.conf: `/etc/pacman.conf.bak-niri-tablet`

## Конфиг жестов

`~/.config/niri-end4/cfg/gestures.kdl` (подключён из `config.kdl`).
Проверить: `niri validate -c ~/.config/niri-end4/config.kdl`

| Жест | Действие |
|---|---|
| 3 пальца вертикально | переключение рабочих столов (анимированное) |
| 3 пальца горизонтально | прокрутка вида по колонкам |
| 4 пальца тап / вертикальный свайп | обзор niri (`toggle-overview`) |
| **свайп вниз от верхнего края** | поиск end4 |
| свайп вверх от нижнего края | экранная клавиатура end4 |
| свайп внутрь от боковых краёв | фокус колонки влево/вправо |
| **диагональный свайп из нижних углов** | левая/правая панель |
| диагональный свайп из верхних углов | левая/правая панель |
| 3 пальца: задержать ~400 мс и свайпнуть | двигать окно (колонку/рабочий стол) |

Старые «клик/ховер по углам» из shell отключены
(`~/.config/illogical-impulse-niri/config.json` → `sidebar.cornerOpen.enable = false`),
иначе они двойным срабатыванием гасили бы угловые свайпы.

## Отладка

В `gestures.kdl` раскомментируй `debug-log`, воспроизведи жест, затем:

```sh
journalctl --user -u niri.service --since -10m | grep gesture-debug
```

Либо раскомментируй `show-touch-points "gestures"` — будут рисоваться точки под пальцами.

## Бэкапы / откат

- `~/.config/niri-end4/config.kdl.bak-gestures-*`
- `~/.config/illogical-impulse-niri/config.json.bak-gestures-*`
- вернуть stock-niri: `sudo pacman -S niri` (предварительно убрав `IgnorePkg = niri`)

После установки обязателен повторный вход в сессию (или перезагрузка).
