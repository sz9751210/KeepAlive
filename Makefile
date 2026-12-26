# Makefile for KeepAlive

.PHONY: all build dist run install test test-install clean

BUILD_DIR := build
APP := $(BUILD_DIR)/KeepAlive.app
INSTALL_DIR ?= /Applications

# Current architecture by default; dist builds both
ARCHS ?= $(shell uname -m)
MIN_MACOS := 13.0

SOURCES := $(wildcard Sources/*.swift)
TEST_SOURCES := $(filter-out Sources/main.swift,$(SOURCES)) Tests/main.swift

all: build

# Ad-hoc signed app bundle
build:
	@rm -rf $(APP)
	@mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	@set -e; for arch in $(ARCHS); do \
		echo "Building $$arch..."; \
		swiftc -O -target $$arch-apple-macos$(MIN_MACOS) $(SOURCES) -o $(BUILD_DIR)/KeepAlive-$$arch; \
	done
	lipo -create $(foreach arch,$(ARCHS),$(BUILD_DIR)/KeepAlive-$(arch)) -output $(APP)/Contents/MacOS/KeepAlive
	@cp Resources/Info.plist $(APP)/Contents/Info.plist
	@cp install.sh $(APP)/Contents/Resources/install.sh
	codesign --force --sign - $(APP)

# Universal release archive with checksum
dist: ARCHS := arm64 x86_64
dist: build
	ditto -c -k --keepParent $(APP) $(BUILD_DIR)/KeepAlive.zip
	cd $(BUILD_DIR) && shasum -a 256 KeepAlive.zip > KeepAlive.zip.sha256

run: build
	open $(APP)

install: build
	ditto $(APP) $(INSTALL_DIR)/KeepAlive.app

test:
	@mkdir -p $(BUILD_DIR)
	swiftc $(TEST_SOURCES) -o $(BUILD_DIR)/KeepAliveTests
	$(BUILD_DIR)/KeepAliveTests

test-install: dist
	./Tests/install.sh

clean:
	rm -rf $(BUILD_DIR)
