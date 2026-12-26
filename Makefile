# Makefile for KeepAlive

.PHONY: all build run install test clean

BUILD_DIR := build
APP := $(BUILD_DIR)/KeepAlive.app
INSTALL_DIR ?= /Applications

SOURCES := $(wildcard Sources/*.swift)
TEST_SOURCES := $(filter-out Sources/main.swift,$(SOURCES)) Tests/main.swift

all: build

# Local build (current architecture), ad-hoc signed
build:
	@mkdir -p $(APP)/Contents/MacOS
	swiftc -O $(SOURCES) -o $(APP)/Contents/MacOS/KeepAlive
	@cp Resources/Info.plist $(APP)/Contents/Info.plist
	codesign --force --sign - $(APP)

run: build
	open $(APP)

install: build
	ditto $(APP) $(INSTALL_DIR)/KeepAlive.app

test:
	@mkdir -p $(BUILD_DIR)
	swiftc $(TEST_SOURCES) -o $(BUILD_DIR)/KeepAliveTests
	$(BUILD_DIR)/KeepAliveTests

clean:
	rm -rf $(BUILD_DIR)
