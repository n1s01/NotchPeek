#!/bin/bash
# Prints the release description: what is new in this version and how to install
# it, in English and Russian.
set -euo pipefail
cd "$(dirname "$0")/.."

section() {
    local notes
    notes="$(awk -v title="## $(cat VERSION)" '/^## /{ inside = ($0 == title); next } inside' "$1" | sed '/./,$!d')"
    [[ -n "$notes" ]] || { echo "error: $1 has no section '## $(cat VERSION)'" >&2; exit 1; }
    echo "$notes"
}

section CHANGELOG.md
cat <<'NOTE'

## Install or update

```bash
curl -fsSL https://raw.githubusercontent.com/n1s01/NotchPeek/main/scripts/install.sh | bash
```

If you download `NotchPeek.zip` with a browser, macOS **blocks** the app, because it doesn't
have Apple's paid verification. Allow it in System Settings → Privacy & Security → Open
Anyway. Needs Apple Silicon and macOS 14 or later.

---

## На русском

NOTE
section CHANGELOG.ru.md
cat <<'NOTE'

Установка и обновление — той же командой. Если скачать `NotchPeek.zip` через браузер, macOS
**заблокирует** запуск: у приложения нет платной проверки Apple. Разрешить его можно в
Системных настройках → «Конфиденциальность и безопасность» → «Все равно открыть».
NOTE
