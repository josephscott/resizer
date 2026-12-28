# Resizer build tasks. Run `make help` for the list.
#
# Scripts/build-app.sh does the real work of assembling and signing the app;
# this Makefile wraps it and adds the everyday run/install/inspect chores.
#
# Signing: set CODESIGN_IDENTITY to pick a certificate, e.g.
#   make CODESIGN_IDENTITY="My Cert"
# The app is rebuilt only when sources change, so after changing the identity
# force a rebuild with `make -B app`.

APP_NAME    := Resizer
APP         := build/$(APP_NAME).app
APP_BIN     := $(APP)/Contents/MacOS/$(APP_NAME)
ZIP         := build/$(APP_NAME).zip
DSYM        := build/$(APP_NAME).dSYM
DSYM_ZIP    := $(DSYM).zip
INSTALL_DIR ?= /Applications

SOURCES := $(shell find Sources -name '*.swift') Package.swift
INPUTS  := $(SOURCES) Resources/Info.plist Resources/AppIcon.icns Scripts/build-app.sh

export CODESIGN_IDENTITY

.DEFAULT_GOAL := app
.PHONY: app zip version notes release debug test check-windows run stop status verify install uninstall icon clean help

## app        Build and sign build/Resizer.app (release, universal)
app: $(APP_BIN)

$(APP_BIN): $(INPUTS)
	Scripts/build-app.sh

## zip        Package the app and its debug symbols for a GitHub release
zip: $(ZIP) $(DSYM_ZIP)

# The README's install command downloads releases/latest/download/Resizer.zip,
# so the release asset must keep this exact name. ditto keeps the signature.
$(ZIP): $(APP_BIN)
	rm -f "$@"
	ditto -c -k --keepParent "$(APP)" "$@"
	@shasum -a 256 "$@"

# Needed to read crash reports from this exact build (see build-app.sh).
$(DSYM_ZIP): $(APP_BIN)
	rm -f "$@"
	ditto -c -k --keepParent "$(DSYM)" "$@"

## version    Set the app version, e.g. make version V=1.2.0
# sed rather than plutil/PlistBuddy, which re-sort the whole file.
version:
	@test -n "$(V)" || { echo "Usage: make version V=1.2.0"; exit 1; }
	@sed -i '' -E '/<key>CFBundle(ShortVersionString|Version)<\/key>/{n;s|<string>[^<]*</string>|<string>$(V)</string>|;}' Resources/Info.plist
	@plutil -lint -s Resources/Info.plist
	@echo "Version: $$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist) ($$(plutil -extract CFBundleVersion raw Resources/Info.plist))"

## notes      Print release notes: V's CHANGELOG.md section and the zip's SHA-256
# Prints only the notes, so it can be piped to pbcopy and pasted into the release.
notes:
	@test -n "$(V)" || { echo "Usage: make notes V=1.2.0" >&2; exit 1; }
	@test -f "$(ZIP)" || { echo "$(ZIP) is missing, run make zip first" >&2; exit 1; }
	@notes="$$(awk -v v='$(V)' '/^## /{f = ($$2 == v); next} f { if ($$0 == "") { b++; next } if (n++) for (; b > 0; b--) print ""; b = 0; print }' CHANGELOG.md)"; \
	test -n "$$notes" || { echo "CHANGELOG.md has no '## $(V)' section" >&2; exit 1; }; \
	printf '%s\n\nSHA-256 of Resizer.zip: %s\n' "$$notes" "$$(shasum -a 256 '$(ZIP)' | cut -d ' ' -f 1)"

## release    Build and publish a pushed tag, e.g. make release V=1.2.0 (DRAFT=1 for a draft)
release:
	@DRAFT="$(DRAFT)" Scripts/release.sh "$(V)"

## debug      Debug build of the bare executable (no .app bundle)
debug:
	swift build

## test       Run the unit tests (needs Xcode, not just the Command Line Tools)
test:
	swift test

## check-windows  Resize and click real test windows (uses the mouse for about 20 seconds)
check-windows:
	Scripts/check-windows.sh

## run        Build, quit any running Resizer, and launch the new build
run: app stop
	open "$(APP)"

## stop       Quit any running Resizer
stop:
	@pkill -x "$(APP_NAME)" && echo "Stopped $(APP_NAME)" || true

## status     Report whether the built app has Accessibility access
status: app
	@out="$$(mktemp)"; \
	open -n -W --stdout "$$out" "$(APP)" --args --accessibility-status; \
	printf 'Accessibility: '; cat "$$out"; rm -f "$$out"

## verify     Check the code signature and show who signed the app
verify: app
	codesign --verify --strict --verbose=2 "$(APP)"
	@codesign -dv "$(APP)" 2>&1 | grep -q 'flags=.*runtime' || { echo "The hardened runtime is off" >&2; exit 1; }
	@codesign -dvv "$(APP)" 2>&1 | grep -E '^(Identifier|Authority|Signature|TeamIdentifier)='

## install    Copy the app to /Applications (override with INSTALL_DIR=...)
install: app stop
	rm -rf "$(INSTALL_DIR)/$(APP_NAME).app"
	ditto "$(APP)" "$(INSTALL_DIR)/$(APP_NAME).app"
	@echo "Installed $(INSTALL_DIR)/$(APP_NAME).app"

## uninstall  Remove the installed app
uninstall: stop
	rm -rf "$(INSTALL_DIR)/$(APP_NAME).app"

## icon       Regenerate Resources/AppIcon.icns
icon:
	swift Scripts/make-icon.swift

## clean      Remove build products
clean:
	rm -rf build .build

## help       List these targets
help:
	@sed -n 's/^## //p' $(MAKEFILE_LIST)
