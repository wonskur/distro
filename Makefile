.PHONY: help check build rebuild run qemu clean

DISTRO ?= /home/builder/distro
REQUIRED_TOOLS := bash gcc g++ make bison flex makeinfo wget cmake pkg-config rsync bc cpio grub-mkrescue xorriso meson ninja gperf python3

help:
	@echo "Available targets:"
	@echo "  make check   - Check required host build tools"
	@echo "  make build   - Build YOL (skips completed heavy steps)"
	@echo "  make rebuild - Force a full rebuild from scratch"
	@echo "  make run     - Boot the built rootfs image in QEMU"
	@echo "  make qemu    - Alias for 'make run'"
	@echo "  make clean   - Remove build, stamp, and image artifacts in $(DISTRO)"

check:
	@missing=""; \
	for cmd in $(REQUIRED_TOOLS); do \
		if ! command -v $$cmd >/dev/null 2>&1; then \
			missing="$$missing $$cmd"; \
		fi; \
	done; \
	if [ -n "$$missing" ]; then \
		echo "Missing required host tools:$$missing" >&2; \
		exit 1; \
	fi
	@if ! python3 -c "import jinja2" >/dev/null 2>&1; then \
		echo "Missing required host Python module: jinja2 (e.g. python-jinja / python3-jinja2)" >&2; \
		exit 1; \
	fi

build: check
	sudo bash build.sh

rebuild: check
	sudo FORCE=1 bash build.sh

run: qemu

qemu:
	DISTRO=$(DISTRO) bash scripts/run-qemu.sh

clean:
	sudo rm -rf $(DISTRO)/build $(DISTRO)/images $(DISTRO)/rootfs $(DISTRO)/initramfs $(DISTRO)/stamps
