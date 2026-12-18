APP := build/PresenterMate.app
BIN := $(APP)/Contents/MacOS/PresenterMate

.PHONY: build run clean
build: $(BIN)

$(BIN): $(wildcard Sources/*.swift) Info.plist Makefile
	mkdir -p $(dir $@)
	cp Info.plist $(APP)/Contents/Info.plist
	swiftc -O -swift-version 6 -target $(shell uname -m)-apple-macos13.0 Sources/*.swift -o $@
	codesign --force --sign - $(APP)

run: build
	open $(APP)

clean:
	rm -rf build
