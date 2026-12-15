APP := build/ToolBox.app
INSTALL_DIR ?= $(HOME)/Applications
SOURCES := $(wildcard Sources/*.swift)
SPARKLE := build/dependencies/Sparkle-2.11.0
ARCHS ?= $(shell uname -m)
ARCH_BINARIES := $(addprefix build/ToolBox-,$(ARCHS))

.PHONY: build run install

build: $(SPARKLE)/.verified
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Frameworks" "$(APP)/Contents/Resources"
	cp Info.plist "$(APP)/Contents/Info.plist"
	for arch in $(ARCHS); do \
		xcrun swiftc -swift-version 5 -O -module-cache-path "build/ModuleCache/$$arch" \
			-target "$$arch-apple-macosx13.0" -F "$(SPARKLE)" -framework Sparkle \
			-Xlinker -rpath -Xlinker @executable_path/../Frameworks \
			$(SOURCES) -o "build/ToolBox-$$arch" || exit; \
	done
	xcrun lipo -create $(ARCH_BINARIES) -output "$(APP)/Contents/MacOS/ToolBox"
	ditto "$(SPARKLE)/Sparkle.framework" "$(APP)/Contents/Frameworks/Sparkle.framework"
	cp Resources/ToolBox.icns "$(APP)/Contents/Resources/ToolBox.icns"
	cp LICENSE "$(APP)/Contents/Resources/ToolBox-LICENSE.txt"
	cp "$(SPARKLE)/LICENSE" "$(APP)/Contents/Resources/Sparkle-LICENSE.txt"
	codesign --force --sign - "$(APP)"
	codesign --verify --deep --strict "$(APP)"

$(SPARKLE)/.verified: Scripts/fetch-sparkle.sh
	sh Scripts/fetch-sparkle.sh

run: build
	open "$(APP)"

install: build
	mkdir -p "$(INSTALL_DIR)"
	ditto "$(APP)" "$(INSTALL_DIR)/ToolBox.app"
	open "$(INSTALL_DIR)/ToolBox.app"
