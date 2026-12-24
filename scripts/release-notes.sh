#!/bin/bash
# Prints the CHANGELOG.md section of the current version.
set -euo pipefail
cd "$(dirname "$0")/.."
awk -v title="## $(cat VERSION)" '/^## /{ inside = ($0 == title); next } inside' CHANGELOG.md | sed '/./,$!d'
