#!/bin/bash
# Обёртка запуска Telegram со встроенной проверкой обновлений.
# Ставится tg-update'ом как /usr/local/bin/telegram.
#
# При запуске: если вышла новая версия — окно «Обновить сейчас?»;
# пока Telegram открыт — раз в CHECK_HOURS часов проверка и уведомление.

BIN=/opt/telegram/Telegram
CHECK_HOURS="${TG_CHECK_HOURS:-6}"
CUR=$(cat /opt/telegram/VERSION 2>/dev/null || echo "?")

# Telegram при первом запуске создаёт собственный ярлык, который запускает бинарник
# в обход этой обёртки. Убираем его, чтобы в меню был один ярлык — с обновлятором.
clean_own_shortcuts() {
  rm -f "$HOME"/.local/share/applications/org.telegram.desktop*.desktop 2>/dev/null
}

# Telegram уже открыт — просто передаём ему аргументы (откроет окно / ссылку tg://)
if pgrep -x Telegram >/dev/null 2>&1; then
  exec "$BIN" "$@"
fi

# Проверка при запуске
if new=$(timeout 15 tg-update --check 2>/dev/null); then
  if zenity --question --title="Telegram" --width=320 \
       --text="Доступна новая версия Telegram: <b>$new</b>\nСейчас установлена: $CUR\n\nОбновить сейчас?" \
       --ok-label="Обновить" --cancel-label="Позже" 2>/dev/null; then
    tg-update 2>&1 | zenity --progress --pulsate --auto-close --no-cancel \
      --title="Telegram" --text="Обновление до $new…" --width=320 2>/dev/null
    if [ "$(cat /opt/telegram/VERSION 2>/dev/null)" != "$new" ]; then
      zenity --error --title="Telegram" --width=320 \
        --text="Обновить не получилось.\nЗапусти в терминале <tt>tg-update</tt>, чтобы увидеть ошибку." 2>/dev/null
    fi
  fi
fi

"$BIN" "$@" &
TG=$!

# Фоновая проверка, пока Telegram открыт
notified=""
elapsed=0
while kill -0 "$TG" 2>/dev/null; do
  sleep 60
  elapsed=$((elapsed + 60))
  [ "$elapsed" -eq 60 ] && clean_own_shortcuts
  if [ $((elapsed % (CHECK_HOURS * 3600))) -eq 0 ]; then
    if new=$(timeout 15 tg-update --check 2>/dev/null) && [ "$new" != "$notified" ]; then
      notify-send -i /opt/telegram/telegram.png "Telegram $new" \
        "Вышла новая версия. Закрой Telegram и открой снова — предложу обновиться." 2>/dev/null
      notified="$new"
    fi
  fi
done
wait "$TG"
