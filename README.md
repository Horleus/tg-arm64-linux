# Telegram Desktop для Linux arm64 (Debian в Termux)

Автосборка актуального Telegram Desktop из официальных исходников под aarch64.
GitHub Actions каждый день проверяет новый релиз, собирает его на нативном
arm64-раннере в официальном окружении Telegram (Rocky Linux 8) и выкладывает
архив в Releases. На телефоне обновление ставится одной командой.

## 1. API-ключи Telegram

1. Зайди на https://my.telegram.org → **API development tools**
2. Создай приложение (название любое, платформа Desktop)
3. Сохрани **api_id** и **api_hash**

## 2. Репозиторий на GitHub

1. Репозиторий `tg-arm64-linux`
   - **Публичный**: arm64-раннеры бесплатные
   - Приватный: проверь, доступен ли тебе раннер `ubuntu-24.04-arm`
2. Залей в него файлы из этого архива (с папкой `.github/workflows`)
3. Settings → Secrets and variables → Actions → New repository secret:
   - `TG_API_ID`: твой api_id
   - `TG_API_HASH`: твой api_hash
4. Actions → **Telegram Desktop arm64** → **Run workflow**

Первая сборка долгая: сначала собираются все библиотеки (Qt, FFmpeg, WebRTC…).
Тяжёлые стадии собираются параллельно на разных раннерах. Если какая-то упадёт по таймауту в 6 часов, нажми
**Re-run failed jobs**, и она продолжит с кэша. Следующие сборки идут
намного быстрее.

> В публичном репозитории готовый бинарник лежит в открытом доступе, и
> api_id/api_hash из него при желании можно извлечь. Для личного
> использования это некритично. Если тебя это беспокоит, сделай репозиторий приватным.

## 3. Установка на телефон (внутри Debian)

```
proot-distro login debian
apt install -y curl xz-utils
curl -fsSL -o /usr/local/bin/tg-update https://raw.githubusercontent.com/Horleus/tg-arm64-linux/main/tg-update.sh
chmod +x /usr/local/bin/tg-update

tg-update
```

Запуск из XFCE: `telegram &`. При первом запуске Telegram сам создаст ярлык в меню.

Обновление: просто `tg-update`.
Для приватного репозитория: `TG_TOKEN=github_pat_... tg-update`
(fine-grained токен с правом Contents: Read на этот репозиторий).
