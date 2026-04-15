SWIFT_PACKAGE_DIR := packages/swift

.PHONY: build test lint lint-fix periphery clean xcode

## Swift

build:
	cd $(SWIFT_PACKAGE_DIR) && swift build

test:
	cd $(SWIFT_PACKAGE_DIR) && swift test

lint:
	swiftlint lint --config .swiftlint.yml

lint-fix:
	swiftlint lint --fix --config .swiftlint.yml

periphery:
	cd $(SWIFT_PACKAGE_DIR) && periphery scan

clean:
	cd $(SWIFT_PACKAGE_DIR) && swift package clean

## Xcode

xcode:
	cd apps/apple && xcodegen generate
