# distro

My own linux distro

### Requirements

```bash
sudo apt update
sudo apt install build-essential bison flex texinfo wget cmake pkg-config qemu-system-x86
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
make run
```
