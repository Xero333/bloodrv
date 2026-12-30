#!/bin/bash
set -euo pipefail
mkdir -p build
cd build
base=https://dl-cdn.alpinelinux.org/alpine/v3.23
fetch() {
    local path=$1 name=$2 digest=$3
    if ! echo "$digest  $name" | sha256sum --status -c -; then
        curl --retry 3 -fsSL "$base/$path" -o "$name.part"
        echo "$digest  $name.part" | sha256sum -c -
        mv "$name.part" "$name"
    fi
}
fetch releases/riscv64/alpine-minirootfs-3.23.8-riscv64.tar.gz root.tar.gz \
    8d811b1aff11a6e40433c219142e06496a4f92dd06d86eefca58f62602ce3f24
fetch main/riscv64/linux-lts-6.18.71-r0.apk linux-lts-6.18.71-r0.apk \
    19e19dfb4510ef0fbc04d459aa646ed05525a117e0e00ef24e51efb906a24d73
fetch community/riscv64/fastfetch-2.56.0-r0.apk fastfetch-2.56.0-r0.apk \
    1cd4e0f3cf2dcdabf8154580f13105bcf721ab60f9afbe5314661270f9ea9936
tar --warning=no-unknown-keyword -xOzf linux-lts-6.18.71-r0.apk boot/vmlinuz-lts | gzip -dc > Image.tmp
mv Image.tmp Image
