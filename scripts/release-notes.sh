#!/bin/bash
# Prints the release description: the CHANGELOG.md section of the current version
# and how to install it.
set -euo pipefail
cd "$(dirname "$0")/.."
NOTES="$(awk -v title="## $(cat VERSION)" '/^## /{ inside = ($0 == title); next } inside' CHANGELOG.md | sed '/./,$!d')"
[[ -n "$NOTES" ]] || { echo "error: CHANGELOG.md has no section '## $(cat VERSION)'" >&2; exit 1; }
echo "$NOTES"
cat <<'NOTE'

## Установка и обновление

```bash
curl -fsSL https://raw.githubusercontent.com/n1s01/NotchPeek/main/scripts/install.sh | bash
```

Если скачать `NotchPeek.zip` через браузер, macOS **заблокирует** запуск: у приложения нет
платной проверки Apple. Разрешить его можно в Системных настройках → «Конфиденциальность и
безопасность» → «Всё равно открыть». Нужны Apple Silicon и macOS 14 или новее.
NOTE
