APP_NAME := MDReader
APP := $(APP_NAME).app
BIN_DIR := $(shell swift build -c release --show-bin-path 2>/dev/null)
PREFIX ?= $(HOME)/.local/bin

.PHONY: build app run test install-cli uninstall-cli clean

build:
	swift build -c release

app: build
	rm -rf "$(APP)"
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Support/Info.plist "$(APP)/Contents/Info.plist"
	cp Support/AppIcon.icns "$(APP)/Contents/Resources/AppIcon.icns"
	cp "$(BIN_DIR)/$(APP_NAME)" "$(APP)/Contents/MacOS/$(APP_NAME)"
	@for bundle in $$(find .build -type d -name '*.bundle' -path '*Products/Release/*'); do \
		cp -R "$$bundle" "$(APP)/Contents/Resources/"; \
	done
	@codesign --force --deep --sign - "$(APP)" 2>/dev/null || true

run: app
	open -n "$(APP)"

run-folder: app
	@test -n "$(FOLDER)" || (echo "usage: make run-folder FOLDER=/path/to/docs"; exit 1)
	open -n "$(APP)" --args "$(FOLDER)"

test:
	swift test

install-cli: app
	install -d "$(PREFIX)"
	@printf '%s\n' \
		'#!/bin/sh' \
		'MDREADER_APP="$(CURDIR)/$(APP)"' \
		'export MDREADER_APP' \
		'exec "$(CURDIR)/bin/mdreader" "$$@"' \
		> "$(PREFIX)/mdreader"
	@chmod 755 "$(PREFIX)/mdreader"
	@echo "Installed $(PREFIX)/mdreader"
	@case ":$$PATH:" in *":$(PREFIX):"*) ;; *) echo "Note: add $(PREFIX) to PATH to run 'mdreader' from anywhere.";; esac

uninstall-cli:
	rm -f "$(PREFIX)/mdreader"

clean:
	swift package clean
	rm -rf .build "$(APP)"
