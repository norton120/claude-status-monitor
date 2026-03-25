APP_NAME = Claude Status Monitor
INSTALL_DIR = $(HOME)/Applications
APP_BUNDLE = $(INSTALL_DIR)/$(APP_NAME).app

.PHONY: build install uninstall run clean

build:
	swift build -c release

run: build
	.build/release/ClaudeStatusMonitor

install: build
	./install.sh

uninstall:
	./install.sh --uninstall

clean:
	swift package clean
