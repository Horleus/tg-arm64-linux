#!/bin/bash
# Установка и обновление Telegram Desktop arm64 из GitHub Releases этого репозитория.
# Запускать внутри Debian (proot) от root.
#
#   tg-update           установить / обновить, если есть новая версия
#   tg-update -f        переустановить текущую версию
#   tg-update --check   только проверить: печатает последнюю версию,
#                       код выхода 0 = есть обновление, 1 = нет, 2 = ошибка
set -uo pipefail

REPO="${TG_REPO:-Horleus/tg-arm64-linux}"
TOKEN="${TG_TOKEN:-}"            # нужен только для приватного репозитория
RAW="https://raw.githubusercontent.com/$REPO/main"
DEST=/opt/telegram

AUTH=()
[ -n "$TOKEN" ] && AUTH=(-H "Authorization: Bearer $TOKEN")

api=$(curl -fsSL --max-time 15 "${AUTH[@]}" "https://api.github.com/repos/$REPO/releases/latest") || {
  echo "Не удалось получить последний релиз (нет интернета или релизов ещё нет)" >&2; exit 2; }
tag=$(grep -m1 '"tag_name"' <<<"$api" | cut -d'"' -f4)
cur=$(cat "$DEST/VERSION" 2>/dev/null || echo "нет")
[ -n "$tag" ] || { echo "В репозитории ещё нет релизов" >&2; exit 2; }

if [ "${1:-}" = "--check" ]; then
  echo "$tag"
  [ "$tag" != "$cur" ] && exit 0 || exit 1
fi

if [ "$tag" = "$cur" ] && [ "${1:-}" != "-f" ]; then
  echo "Уже стоит последняя версия: $tag"
  exit 0
fi

set -e
echo "Ставлю $tag (сейчас: $cur)"

# Зависимости обёртки-обновлятора
need=()
command -v zenity    >/dev/null || need+=(zenity)
command -v notify-send >/dev/null || need+=(libnotify-bin)
command -v pgrep     >/dev/null || need+=(procps)
command -v xz        >/dev/null || need+=(xz-utils)
if [ ${#need[@]} -gt 0 ]; then
  echo "Доустанавливаю: ${need[*]}"
  apt-get install -y -qq "${need[@]}" >/dev/null
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ -n "$TOKEN" ]; then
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

# Обёртка-обновлятор, иконка, ярлык в меню и свежая версия этого скрипта
curl -fsSL "${AUTH[@]}" -o "$tmp/launcher" "$RAW/telegram-launcher.sh" \
  && install -m 755 "$tmp/launcher" /usr/local/bin/telegram
curl -fsSL "${AUTH[@]}" -o "$DEST/telegram.png" "$RAW/telegram.png" || true
cat > /usr/share/applications/telegram-arm64.desktop <<EOF
[Desktop Entry]
Name=Telegram
Comment=Telegram Desktop (arm64, своя сборка)
Exec=/usr/local/bin/telegram -- %u
Icon=$DEST/telegram.png
Terminal=false
Type=Application
Categories=Network;InstantMessaging;Chat;
MimeType=x-scheme-handler/tg;
StartupWMClass=TelegramDesktop
EOF
if curl -fsSL "${AUTH[@]}" -o "$tmp/tg-update" "$RAW/tg-update.sh"; then
  install -m 755 "$tmp/tg-update" /usr/local/bin/tg-update
fi

missing=$(ldd "$DEST/Telegram" | grep 'not found' || true)
if [ -n "$missing" ]; then
  echo "Не хватает библиотек:"
  echo "$missing"
  echo "Найди пакет: apt install apt-file && apt-file update && apt-file search <имя.so>"
fi

echo "Готово: $tag. Запуск: Меню → Интернет → Telegram (или команда telegram)"
