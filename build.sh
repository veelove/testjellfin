#!/bin/sh
# 构建群晖 SPK：./build.sh
# 注意：DSM 7 手动安装要求 .spk 为未压缩的 tar（非 tar.gz），否则提示“套件文件格式不正确”
# 注意：DSM 7 升级安装还会校验 INFO 里的 checksum（package.tgz 的 md5），
#       并要求 scripts/preupgrade、scripts/postupgrade 同时存在，
#       缺任一项都只提示“套件文件格式不正确”（卸载后全新安装则不会触发）。
set -e

cd "$(dirname "$0")"
ROOT=$(pwd)
export COPYFILE_DISABLE=1

VERSION=$(sed -n 's/^version="\(.*\)"$/\1/p' INFO)
SPK="dist/Jellyfin-x86_64-${VERSION}.spk"

for hook in preupgrade postupgrade; do
    if [ ! -f "scripts/$hook" ]; then
        echo "缺少 scripts/$hook（DSM 升级安装必需）" >&2
        exit 1
    fi
done

chmod 755 scripts/*
python3 make_icons.py >/dev/null

rm -rf dist
mkdir -p dist
rm -f package.tgz

# package.tgz -> 解压到 /var/packages/jellyfin/target
tar -czf package.tgz --format=ustar --exclude='.DS_Store' -C pkg .

# 升级安装时 DSM 会比对 INFO 里的 checksum 与 package.tgz 的 md5，缺失即判为格式错误。
# INFO 保持源码版本不含 checksum，构建时写入临时副本，避免每次构建都产生仓库改动。
if command -v md5 >/dev/null 2>&1; then
    CHECKSUM=$(md5 -q package.tgz)
else
    CHECKSUM=$(md5sum package.tgz | cut -d' ' -f1)
fi
INFO_DIR=$(mktemp -d)
trap 'rm -rf "$INFO_DIR"' EXIT
grep -v '^checksum=' INFO >"$INFO_DIR/INFO"
printf 'checksum="%s"\n' "$CHECKSUM" >>"$INFO_DIR/INFO"

# SPK 根：INFO、package.tgz、图标、scripts、conf
tar -cf "$SPK" --format=ustar --exclude='.DS_Store' \
    -C "$INFO_DIR" INFO \
    -C "$ROOT" package.tgz PACKAGE_ICON.PNG PACKAGE_ICON_256.PNG scripts conf

echo "构建完成: $(pwd)/$SPK"
echo "package.tgz checksum: $CHECKSUM"
tar -tvf "$SPK"
