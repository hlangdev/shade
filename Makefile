.PHONY: build run test install clean

PREFIX ?= $(HOME)/.local
HLC ?= hlc
OPT ?= -O2
BIN := build/shade

build:
	@mkdir -p build
	$(HLC) build $(OPT) -o $(BIN)

run: build
	./$(BIN)

test:
	$(HLC) test -I src tests/shade_test.hln
	$(HLC) test -I src tests/shade_core_bugs_test.hln
	$(HLC) test -I src tests/shade_render_bugs_test.hln

install: build
	./scripts/install.sh --no-build --prefix="$(PREFIX)"

clean:
	rm -rf build
