#!/bin/bash
# Установка/обновление Telegram Desktop arm64 из своих GitHub Releases.
# Запускать внутри Debian (proot) от root:  tg-update      (или tg-update -f — переустановить)
set -euo pipefail

REPO="${TG_REPO:-Horleus/tg-arm64-linux}"   # репозиторий со сборками
TOKEN="${TG_TOKEN:-}"                   # нужен только для приватного репозитория
DEST=/opt/telegram

AUTH=()
[ -n "$TOKEN" ] && AUTH=(-H "Authorization: Bearer $TOKEN")

api=$(curl -fsSL "${AUTH[@]}" "https://api.github.com/repos/$REPO/releases/latest")
tag=$(grep -m1 '"tag_name"' <<<"$api" | cut -d'"' -f4)
cur=$(cat "$DEST/VERSION" 2>/dev/null || echo "нет")

if [ "$tag" = "$cur" ] && [ "${1:-}" != "-f" ]; then
  echo "Уже стоит последняя версия: $tag"
  exit 0
fi
echo "Ставлю $tag (сейчас: $cur)"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ -n "$TOKEN" ]; then
  # Приватный репо: качаем через API по id ассета
  asset=$(grep -o '"url": *"https://api.github.com/repos/[^"]*/releases/assets/[0-9]*"' <<<"$api" \
          | head -1 | cut -d'"' -f4)
  curl -fL "${AUTH[@]}" -H "Accept: application/octet-stream" -o "$tmp/tg.tar.xz" "$asset"
else
  url=$(grep -o 'https://[^"]*linux-arm64\.tar\.xz' <<<"$api" | head -1)
  curl -fL -o "$tmp/tg.tar.xz" "$url"
fi

mkdir -p "$DEST"
tar -xJf "$tmp/tg.tar.xz" -C "$DEST"
echo "$tag" > "$DEST/VERSION"
ln -sf "$DEST/Telegram" /usr/local/bin/telegram

missing=$(ldd "$DEST/Telegram" | grep 'not found' || true)
if [ -n "$missing" ]; then
  echo "Не хватает библиотек:"
  echo "$missing"
  echo "Найди пакет: apt install apt-file && apt-file update && apt-file search <имя.so>"
fi

echo "Готово: $tag. Запуск: telegram &"
