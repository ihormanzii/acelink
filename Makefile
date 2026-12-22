VERSION := $(shell cat VERSION)
DOCKER_DEFAULT_PLATFORM := linux/arm64

IMAGE ?= ihormanzii/acelink-arm64

.PHONY: docker install app build release tag
docker:
	# Create docker image
	docker build --platform $(DOCKER_DEFAULT_PLATFORM) . --tag "$(IMAGE):$(VERSION)" --progress=plain

app:
	xcodebuild -quiet -scheme 'Ace Link' -configuration Release \
		-derivedDataPath builds/DerivedData ARCHS=arm64 MARKETING_VERSION="$(VERSION)" \
		CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual build

install: docker app
	sh scripts/install.sh "$(DESTDIR)"

build: app

release: docker app
	bash scripts/export-image.sh
	bash scripts/package.sh

tag:
	git tag "v$(VERSION)"
	git push origin "refs/tags/v$(VERSION)"
