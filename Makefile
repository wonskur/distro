.PHONY: help build run qemu clean

DISTRO ?= /home/builder/distro

help:
	@echo "Available targets:"
	@echo "  make build  - Build the entire distro (requires sudo)"
	@echo "  make run    - Boot the built rootfs image in QEMU"
	@echo "  make qemu   - Alias for 'make run'"
	@echo "  make clean  - Remove build and image artifacts in $(DISTRO)"

build:
	sudo bash build.sh

run: qemu

qemu:
	DISTRO=$(DISTRO) bash scripts/run-qemu.sh

clean:
	sudo rm -rf $(DISTRO)/build $(DISTRO)/images $(DISTRO)/rootfs $(DISTRO)/initramfs
