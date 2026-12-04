#!/bin/bash
# Генерирует Dockerfile официального окружения сборки Telegram (Release, без LTO)
# и накладывает правки, нужные для сборки под aarch64.
# Использование: ci/gen-dockerfile.sh <путь к Telegram/build/docker/centos_env>
set -euo pipefail
cd "$1"
DEBUG= LTO= python3 gen_dockerfile.py > /tmp/Dockerfile
mv /tmp/Dockerfile Dockerfile

# 1. Rocky Linux 8 aarch64: devel-пакеты иногда опережают базовые в зеркалах
sed -i 's/^dnf -y install cmake/dnf -y install --nobest cmake/' Dockerfile
grep -q -- '--nobest cmake' Dockerfile

# 2. rnnoise v0.2: NEON-код подключает несуществующий os_support.h
#    (в upstream master исправлено так же: common.h + RNN_CLEAR)
python3 - <<'PY'
p = 'Dockerfile'
s = open(p).read()
old = 'git clone -b v0.2 --depth=1 https://github.com/xiph/rnnoise.git\ncd rnnoise\n'
fix = old + ("sed -i -e 's|#include \"os_support.h\"|#include \"common.h\"|' "
             "-e 's/OPUS_CLEAR(/RNN_CLEAR(/g' src/vec_neon.h\n")
if old in s:
    open(p, 'w').write(s.replace(old, fix, 1))
    print('rnnoise: правка NEON применена')
else:
    print('rnnoise: правка не нужна (версия изменилась)')
PY
