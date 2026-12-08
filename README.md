# YOL

### Requirements

Debian / Ubuntu:

```bash
sudo apt update
sudo apt install build-essential bison flex texinfo wget cmake pkg-config rsync bc cpio xorriso grub-pc-bin qemu-system-x86 meson ninja-build gperf python3-jinja2
```

Arch Linux:

```bash
sudo pacman -S base-devel bison flex texinfo wget cmake pkgconf rsync bc cpio xorriso grub qemu-system-x86 meson ninja gperf python-jinja
```

### Build

```bash
make build
```

Or run directly:

```bash
sudo bash build.sh
```

### Run in QEMU

```bash
sudo cp /home/builder/distro/images/distro.iso . && sudo chown $USER:$USER distro.iso
make run
```


