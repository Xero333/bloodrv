#!/bin/bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tar xzf build/root.tar.gz -C "$tmp"
tar --warning=no-unknown-keyword -xzf build/fastfetch-2.56.0-r0.apk -C "$tmp" usr/bin/fastfetch
install -m755 init "$tmp/init"
install -m644 profile "$tmp/root/.profile"
(cd "$tmp"; find . -print0 | LC_ALL=C sort -z | cpio --quiet --null -o -H newc --owner=0:0) >build/init.cpio
end=$((0x90000000 + $(stat -c%s build/init.cpio)))
sed "s/INIT_END/$end/" board.dts | dtc -O dtb -o build/board.dtb
sed "s/INIT_END/$end/;s/quiet loglevel=2/earlycon=sbi loglevel=7/" board.dts |
    dtc -O dtb -o build/verbose.dtb
