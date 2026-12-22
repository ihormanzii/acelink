VERSION := $(shell cat VERSION)
ARCHIVEDIR ?= $(CURDIR)/builds/archives/Ace.Link.$(VERSION).xcarchive
RELEASEDIR ?= $(CURDIR)/builds/Ace.Link.$(VERSION)
DOCKER_BUILDKIT ?= 1
DOCKER_DEFAULT_PLATFORM := linux/arm64

IMAGE ?= acelink-local:arm64-v2

.PHONY: docker install
docker:
	# Create docker image
	docker build --platform $(DOCKER_DEFAULT_PLATFORM) . --tag "$(IMAGE)" --progress=plain

install: docker
	xcodebuild -quiet -scheme 'Ace Link' -configuration Release \
		-derivedDataPath builds/DerivedData ARCHS=arm64 \
		CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual build
	sh scripts/install.sh "$(DESTDIR)"

build:
	# Create a build
	agvtool new-marketing-version $(VERSION)
	xcodebuild -scheme 'Ace Link' archive -archivePath $(ARCHIVEDIR)

tag:
	# Create a new release tag
	git tag $(VERSION)
	git push origin --tags

release:
	# Create a new release DMG from the latest build
	rm -rf $(RELEASEDIR)
	mkdir -p $(RELEASEDIR)
	cp -R '$(ARCHIVEDIR)/Products/Applications/Ace Link.app' $(RELEASEDIR)
	ln -s /Applications $(RELEASEDIR)/Applications
	hdiutil create -volname "Ace Link $(VERSION)" -srcfolder $(RELEASEDIR) -ov -format UDZO $(RELEASEDIR).dmg
	rm -rf $(RELEASEDIR)
	open -a finder $(CURDIR)/builds
	open https://github.com/blaise-io/acelink/releases/new
