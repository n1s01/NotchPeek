# Для разработчиков

## Сборка

Нужны Xcode Command Line Tools.

```bash
./scripts/build.sh --install
```

Скрипт соберёт `dist/NotchPeek.app`, скопирует его в `~/Applications` и запустит. Без
сертификата владельца сборка подписывается локально, и разрешения, выданные приложению,
macOS забывает после каждой пересборки.

## Версии и релизы

Правила — в [CLAUDE.md](CLAUDE.md). Коротко: изменили приложение — поднимите `VERSION` и
опишите изменение в `CHANGELOG.md`, остальное сделает GitHub Actions.

## Устройство

| Файл | Роль |
| --- | --- |
| `SkyLight.swift` | Приватные функции WindowServer и слой поверх всех десктопов |
| `SpaceReader.swift` | Порядок десктопов и приложения на них |
| `SwipeSampler.swift` | Положение свайпа по сдвигу обоев, в отдельном потоке |
| `Settings.swift` | Настройки |
| `ScreenLayout.swift` | Размеры чёлки и строки меню, взятые у самого экрана |
| `DisplayOverlay.swift` | Анимация для одного дисплея |
| `OverlayWindow.swift` | Окно с готовой картинкой: движется само окно, а не его содержимое, потому что во время свайпа macOS содержимое не обновляет |
| `IconProbe.swift` | Невидимый значок, который показывает, где начинаются остальные |
| `MenuBarReader.swift` | Сколько места у чёлки занимает строка меню |
| `ClusterLayer.swift` | Иконки одного десктопа |
| `DropPanel.swift` | Клики по чёлке и окно капли |
| `HoverIntent.swift` | Отличает остановку курсора на чёлке от пролёта мимо |
| `DropScene.swift` | Анимация капли и ряд десктопов в ней |
| `DropShape.swift` | Контур капли: две фигуры, слитые «поверхностным натяжением» |
| `SpaceSwitcher.swift` | Переход на десктоп через активацию своего невидимого окна на нём |

SIP отключать не надо. Используются приватные API macOS, поэтому в App Store такое
приложение не примут.

## Диагностика

```bash
dist/NotchPeek.app/Contents/MacOS/NotchPeek --dump
dist/NotchPeek.app/Contents/MacOS/NotchPeek --preview preview.png
dist/NotchPeek.app/Contents/MacOS/NotchPeek --preview-drop drop.png
```

Автозапуск из командной строки: `--login on` и `--login off`.

## Ролики

Гифки в README целиком нарисованы: капля и иконки у чёлки — настоящий код приложения, а
рабочие столы и окна выдуманы. Пересобрать их (нужен ffmpeg):

```bash
./scripts/showcase.sh
```

Один ролик — `./scripts/showcase.sh install`; сценарии лежат в `scripts/showcase/Films.swift`.
