.PHONY: all run test verify image
.DELETE_ON_ERROR:

all: build/bloodrv image

build/bloodrv: $(wildcard *.blood) terminal.c
	mkdir -p build
	blood build --opt 1 -o $@

build/Image build/root.tar.gz build/fastfetch-2.56.0-r0.apk &: fetch.sh
	bash fetch.sh
	touch build/root.tar.gz build/fastfetch-2.56.0-r0.apk

build/init.cpio build/board.dtb build/verbose.dtb &: init profile board.dts pack.sh build/root.tar.gz build/fastfetch-2.56.0-r0.apk
	bash pack.sh

image: build/Image build/init.cpio build/board.dtb build/verbose.dtb

run: all
	@./build/bloodrv

test:
	blood check
	blood lint
	blood test
	clang -Wall -Wextra -Werror -fsyntax-only terminal.c

verify: test all
	python3 console.py
