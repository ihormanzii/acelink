VERSION := $(shell cat VERSION)
DOCKER_DEFAULT_PLATFORM := linux/arm64

IMAGE ?= ihormanzii/acelink-arm64

.PHONY: docker install app build release
docker:
	# Create docker image
	docker build --platform $(DOCKER_DEFAULT_PLATFORM) . --tag "$(IMAGE):$(VERSION)" --progress=plain

app:
	swiftc -typecheck -swift-version 6 -strict-concurrency=complete -warnings-as-errors scripts/handler.swift
	xcodebuild -quiet -scheme 'Ace Link' -configuration Release -destination 'platform=macOS,arch=arm64' SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
		-derivedDataPath builds/DerivedData ARCHS=arm64 MARKETING_VERSION="$(VERSION)" \
		CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual build
	sh scripts/bundle-context.sh

install: app
	sh scripts/install.sh "$(DESTDIR)"

build: app

release: app
	bash scripts/package.sh
