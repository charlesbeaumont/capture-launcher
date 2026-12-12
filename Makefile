# Capture — build, bundle, icon generation, and install.
#
#   make build    debug build via SwiftPM
#   make app      build/Capture.app (release, Kon icon, Info.plist, ad-hoc signed)
#   make install  install build/Capture.app to /Applications/Capture.app
#   make open     build, install, and launch /Applications/Capture.app
#   make release  package dist/Capture-*-macos-*.dmg + .zip + SHA256SUMS.txt
#   make icon     redraw Resources/AppIcon-1024.png, Resources/AppIcon.icns, TrayIcon.png, and docs/icon.png

VERSION      := 1.0.0
BUILD_NUM    := 19
BUNDLE_ID    := com.charlesbeaumont.Capture
MIN_MACOS    := 26.0
APP_BUNDLE   := build/Capture.app
ICON_VARIANT ?= 1-kon-shironeri

.PHONY: build release-bin app install open release icon clean

build:
	swift build

release-bin:
	swift build -c release

app: release-bin
	rm -rf "$(APP_BUNDLE)"
	mkdir -p "$(APP_BUNDLE)/Contents/MacOS" "$(APP_BUNDLE)/Contents/Resources"
	cp .build/release/Capture "$(APP_BUNDLE)/Contents/MacOS/Capture"
	if [ -d .build/release/KeyboardShortcuts_KeyboardShortcuts.bundle ]; then \
		cp -R .build/release/KeyboardShortcuts_KeyboardShortcuts.bundle "$(APP_BUNDLE)/Contents/Resources/"; \
	fi
	sed \
		-e 's/\$$(EXECUTABLE_NAME)/Capture/g' \
		-e 's/\$$(PRODUCT_BUNDLE_IDENTIFIER)/$(BUNDLE_ID)/g' \
		-e 's/\$$(MARKETING_VERSION)/$(VERSION)/g' \
		-e 's/\$$(CURRENT_PROJECT_VERSION)/$(BUILD_NUM)/g' \
		-e 's/\$$(MACOSX_DEPLOYMENT_TARGET)/$(MIN_MACOS)/g' \
		Sources/Info.plist > "$(APP_BUNDLE)/Contents/Info.plist"
	cp Resources/AppIcon.icns "$(APP_BUNDLE)/Contents/Resources/AppIcon.icns"
	cp Resources/TrayIcon.png "$(APP_BUNDLE)/Contents/Resources/TrayIcon.png"
	printf 'APPL????' > "$(APP_BUNDLE)/Contents/PkgInfo"
	codesign --force --sign - --timestamp=none "$(APP_BUNDLE)"
	@echo "Built $(APP_BUNDLE) ($(VERSION))"

install: app
	@pkill -x Capture 2>/dev/null || true
	@sleep 0.3
	rm -rf /Applications/Capture.app
	ditto "$(APP_BUNDLE)" /Applications/Capture.app
	@echo "Installed /Applications/Capture.app ($(VERSION))"

open: install
	open /Applications/Capture.app

release:
	./scripts/package-release.sh

icon:
	mkdir -p Resources docs
	swift scripts/icon-capture.swift Resources $(ICON_VARIANT)
	mv Resources/$(ICON_VARIANT).png Resources/AppIcon-1024.png
	cp Resources/AppIcon-1024.png docs/icon.png
	swift scripts/icon-capture.swift --tray Resources/TrayIcon.png
	rm -rf Resources/AppIcon.iconset
	mkdir -p Resources/AppIcon.iconset
	for s in 16 32 128 256 512; do \
		sips -z $$s $$s Resources/AppIcon-1024.png --out Resources/AppIcon.iconset/icon_$${s}x$${s}.png >/dev/null; \
		sips -z $$((s*2)) $$((s*2)) Resources/AppIcon-1024.png --out Resources/AppIcon.iconset/icon_$${s}x$${s}@2x.png >/dev/null; \
	done
	iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
	rm -rf Resources/AppIcon.iconset
	@echo "Built Resources/AppIcon.icns ($(ICON_VARIANT))"

clean:
	swift package clean
	rm -rf build
