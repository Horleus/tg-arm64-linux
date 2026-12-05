#!/bin/bash
# Установка MikroTik WinBox 3.43 в Debian arm64 (proot / Termux) через Box64 + Wine x86_64.
# Запускать от root внутри Debian:  bash winbox-install.sh
# Повторный запуск безопасен: уже установленное пропускается.
#
# Что ставится:
#   box64 (сборка для Android)   -> /usr/bin/box64
#   Wine 11.0 x86_64 (WoW64)     -> /opt/wine-x64
#   WinBox 3.43 (64-bit)         -> /opt/winbox/winbox64.exe
#   команда запуска              -> /usr/local/bin/winbox
#   пункт меню                   -> Applications → Internet → WinBox
set -euo pipefail

WINE_VER="11.0"
WINE_URL="https://github.com/Kron4ek/Wine-Builds/releases/download/${WINE_VER}/wine-${WINE_VER}-amd64-wow64.tar.xz"
WINBOX_URLS=(
  "https://upgrade.mikrotik.com/routeros/winbox/3.43/winbox64.exe"
  "https://download.mikrotik.com/routeros/winbox/3.43/winbox64.exe"
)

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '    \033[32m✓\033[0m %s\n' "$*"; }

[ "$(id -u)" -eq 0 ] || { echo "Запусти от root"; exit 1; }
[ "$(uname -m)" = "aarch64" ] || { echo "Скрипт для arm64 (aarch64)"; exit 1; }

step "Пакеты"
apt-get update -qq
apt-get install -y -qq gpg wget curl unzip icoutils procps xz-utils >/dev/null
ok "gpg wget unzip icoutils procps xz-utils"

step "Box64"
if command -v box64 >/dev/null; then
  ok "уже установлен: $(box64 -v 2>/dev/null | head -1)"
else
  wget -qO- https://pi-apps-coders.github.io/box64-debs/KEY.gpg \
    | gpg --dearmor --yes -o /usr/share/keyrings/box64-archive-keyring.gpg
  cat > /etc/apt/sources.list.d/box64.sources <<'EOF'
Types: deb
URIs: https://Pi-Apps-Coders.github.io/box64-debs/debian
Suites: ./
Signed-By: /usr/share/keyrings/box64-archive-keyring.gpg
EOF
  if apt-get update -qq && apt-get install -y -qq box64-android >/dev/null; then
    ok "box64-android из Pi-Apps-Coders"
  else
    echo "    Репозиторий Pi-Apps недоступен, ставлю box64 из Debian"
    rm -f /etc/apt/sources.list.d/box64.sources
    apt-get update -qq && apt-get install -y -qq box64 >/dev/null
    ok "box64 из Debian"
  fi
fi

step "Wine ${WINE_VER} x86_64 (WoW64)"
if [ -x /opt/wine-x64/bin/wine ]; then
  ok "уже есть в /opt/wine-x64"
else
  tmp=$(mktemp -d)
  wget -q --show-progress -O "$tmp/wine.tar.xz" "$WINE_URL"
  tar -xJf "$tmp/wine.tar.xz" -C "$tmp"
  rm -rf /opt/wine-x64
  mv "$tmp"/wine-*-amd64-wow64 /opt/wine-x64
  rm -rf "$tmp"
  ok "распакован в /opt/wine-x64"
fi

step "WinBox 3.43"
mkdir -p /opt/winbox
if [ -s /opt/winbox/winbox64.exe ]; then
  ok "уже скачан"
else
  for u in "${WINBOX_URLS[@]}"; do
    if wget -q -O /opt/winbox/winbox64.exe "$u"; then ok "скачан с $u"; break; fi
  done
  [ -s /opt/winbox/winbox64.exe ] || { echo "Не удалось скачать WinBox"; exit 1; }
fi

step "Иконка"
if [ -s /opt/winbox/winbox.png ]; then
  ok "уже есть"
else
  ( cd /opt/winbox
    wrestool -x -t 14 winbox64.exe -o winbox.ico 2>/dev/null \
      && icotool -x winbox.ico 2>/dev/null \
      && mv "$(ls -S winbox_*.png | head -1)" winbox.png ) || true
  rm -f /opt/winbox/winbox_*.png /opt/winbox/winbox.ico
  [ -s /opt/winbox/winbox.png ] && ok "извлечена из winbox64.exe" || echo "    иконку извлечь не удалось, будет стандартная"
fi

step "Команды запуска"
cat > /usr/local/bin/wineserver-x64 <<'EOF'
#!/bin/bash
exec box64 /opt/wine-x64/bin/wineserver "$@"
EOF

cat > /usr/local/bin/winbox <<'EOF'
#!/bin/bash
# Запуск WinBox через Box64 + Wine x86_64
export DISPLAY=${DISPLAY:-:0} WINEDEBUG=-all BOX64_LOG=0
export WINESERVER=/usr/local/bin/wineserver-x64
# Кэш переведённого x86-кода на диске: повторные запуски быстрее (новые версии Box64)
export BOX64_DYNACACHE=1
# Только производительные ядра (на S23 Ultra это 3–7), если система позволяет
TS=""
taskset -c 3-7 true 2>/dev/null && TS="taskset -c 3-7"
mkdir -p "$HOME/.wine"
if ! pgrep -f wine-x64/bin/wineserver >/dev/null; then
  # -p без числа: сервер живёт до перезапуска рабочего стола
  setsid $TS wineserver-x64 -p </dev/null >/dev/null 2>&1 &
  sleep 3
fi
exec $TS box64 /opt/wine-x64/bin/wine /opt/winbox/winbox64.exe "$@" </dev/null
EOF
chmod +x /usr/local/bin/wineserver-x64 /usr/local/bin/winbox
# Перезапустить старый wineserver, чтобы применились новые настройки
pkill -f wine-x64/bin/wineserver 2>/dev/null || true
ok "/usr/local/bin/winbox (постоянный wineserver, кэш Box64, быстрые ядра)"

step "Пункт меню"
ICON=/opt/winbox/winbox.png
[ -s "$ICON" ] || ICON=network-workgroup
cat > /usr/share/applications/winbox.desktop <<EOF
[Desktop Entry]
Name=WinBox
Comment=MikroTik RouterOS (WinBox 3.43 через Wine + Box64)
Exec=/usr/local/bin/winbox
Icon=$ICON
Terminal=false
Type=Application
Categories=Network;
StartupWMClass=winbox64.exe
EOF
ok "Applications → Internet → WinBox"

# Обновить меню XFCE, если сессия запущена
DISPLAY=${DISPLAY:-:0} xfce4-panel -r >/dev/null 2>&1 || true

printf '\n\033[1;32mГотово!\033[0m Запуск: меню Applications → Internet → WinBox или команда winbox\n'
printf 'Первый запуск 1–5 минут (Wine создаёт среду через эмуляцию).\n'
