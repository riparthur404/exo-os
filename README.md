# exo OS

A minimal ARM64 (AArch64) Linux distribution built with [Buildroot](https://buildroot.org/), designed to run in [UTM SE](https://docs.getutm.app/) on iPhone and iPad.

## Overview

exo OS is a terminal-only Linux distribution that boots via UEFI with GRUB2 on AArch64. It provides:

- **AArch64 UEFI boot** with GRUB2 bootloader
- **Serial console** (ttyAMA0) for terminal interaction
- **Automatic login** as user `exo` on serial console
- **SSH server** (Dropbear) for remote access
- **Python 3** with pip
- **Persistent writable ext4** data partition
- **Custom MOTD** at `/etc/motd`

## Important: UTM SE Limitations on iPhone XR

### Performance

- **No JIT compilation**: UTM SE on iOS cannot use Just-In-Time compilation due to Apple's restrictions. This means QEMU runs in interpreter mode only, making it **significantly slower** than native execution or even UTM on macOS.
- **Expected performance**: Basic terminal operations, SSH, and Python scripts will work but slowly. Expect 5-20x slowdown compared to native ARM64 Linux.
- **Memory limits**: iOS restricts VMs to approximately 1/2 of device physical RAM. iPhone XR has 3GB RAM, so ~1.5GB is available for the VM.

### Compatibility

- **ARM64 emulation**: While iPhone XR has an ARM64 (A12 Bionic) processor, UTM SE still uses QEMU TCG (Tiny Code Generator) emulation, not hardware virtualization. This is because iOS does not expose hardware virtualization APIs to third-party apps.
- **Boot time**: Expect several minutes for the system to boot due to emulation overhead.
- **Responsiveness**: Terminal commands will have noticeable delay. Complex operations (package installation, compilation) will be very slow.

### What Works

- ✅ UEFI boot with GRUB2
- ✅ Serial console login
- ✅ SSH access (via port forwarding)
- ✅ Basic terminal operations
- ✅ Python 3 and pip (slow but functional)
- ✅ File operations on ext4 filesystems

### What's Slow

- ⚠️ Boot time (expect 3-10 minutes)
- ⚠️ Command execution (noticeable delay)
- ⚠️ Network operations (slow)
- ⚠️ Python script execution (very slow for complex scripts)

## Quick Start

### Prerequisites

1. iPhone or iPad with UTM SE installed from the App Store
2. At least 2GB free storage
3. USB-C to Ethernet adapter (optional, for network access)

### Building the ISO

```bash
# Clone this repository
git clone https://github.com/riparthur404/exo-os.git
cd exo-os

# Run the build script (requires Docker or Buildroot prerequisites)
./build.sh

# Or build using Docker
docker run --rm -v $(pwd):/workspace -w /workspace ubuntu:22.04 \
  bash -c "apt-get update && apt-get install -y build-essential && ./build.sh"
```

The build script will:
1. Download Buildroot 2025.02.20 (LTS)
2. Configure with exo OS defconfig
3. Build the toolchain and rootfs
4. Create bootable UEFI ISO and disk image

### Importing to UTM SE

1. **Download the ISO**: Get `exo-os-*.iso` from the GitHub Actions artifacts or build locally

2. **Transfer to iPhone**: Use Files app, AirDrop, or iCloud Drive

3. **Create VM in UTM SE**:
   - Open UTM SE
   - Tap "+" to create new VM
   - Choose "Virtualize" (not Emulate)
   - Select "Linux" as OS
   - Name: "exo OS"

4. **Configure VM settings**:
   - **System**:
     - Architecture: `aarch64`
     - System: `virt`
     - Memory: `1024` MB (or adjust based on device)
     - CPU Cores: `2` (or `4` for better performance)
   - **Display**: Leave default or disable if using serial only
   - **Drive**: 
     - Delete default drive
     - Add Drive → Import → Select `exo-os-*.iso`
     - Interface: `VirtIO`
   - **Network**:
     - Emulated VLAN: `virtio`
     - MAC address: Leave default
   - **Serial**:
     - Enable Serial (Device: `virtio`)
     - This is your main console!

5. **Boot the VM**:
   - Start the VM
   - Tap the screen to show keyboard
   - You should see GRUB menu, then boot to login prompt
   - Automatic login as `exo` should occur after a few moments

6. **Access via SSH** (optional):
   - If using port forwarding in UTM SE, connect via SSH
   - Default: `ssh exo@localhost -p 2222` (if forwarded)
   - Password: `exo` (change immediately!)

## Project Structure

```
exo-os/
├── README.md                 # This file
├── build.sh                  # Reproducible build script
├── configs/
│   ├── exo_os_defconfig     # Buildroot configuration
│   └── linux-fragment.config # Kernel config fragment
├── board/
│   └── exo_os/
│       ├── post_build.sh     # Post-build customization
│       ├── post_image.sh     # Post-image ISO creation
│       └── grub.cfg          # GRUB configuration
├── rootfs_overlay/
│   └── etc/
│       ├── motd              # Message of the day
│       ├── ssh/
│       │   └── sshd_config   # SSH server config
│       └── init.d/
│           └── S01exo        # Auto-login script
├── external.mk               # External packages (if any)
└── .github/
    └── workflows/
        └── build.yml         # GitHub Actions CI/CD
```

## Technical Details

### Buildroot Configuration

- **Version**: Buildroot 2025.02.20 (LTS, supported until March 2028)
- **Architecture**: AArch64 (64-bit ARM)
- **Kernel**: Linux 6.12.x with UEFI support
- **Bootloader**: GRUB2 (UEFI mode)
- **Filesystem**: ext4 (root and data partitions)
- **Init system**: BusyBox init

### Disk Layout

The generated disk image contains:
1. **Partition 1**: EFI System Partition (FAT32, 64MB)
   - GRUB2 EFI bootloader
   - Kernel and initramfs
2. **Partition 2**: Root filesystem (ext4, ~1GB)
   - Minimal Linux system
   - User `exo` with home directory
3. **Partition 3**: Data partition (ext4, 512MB)
   - Mounted at `/data`
   - Persistent writable storage

### Boot Process

1. UEFI firmware loads GRUB2 from EFI partition
2. GRUB2 loads kernel with serial console parameters
3. Kernel mounts root filesystem
4. System boots to serial console
5. Automatic login as `exo` triggers
6. MOTD displayed
7. Shell prompt available

### Serial Console Configuration

- **Device**: `/dev/ttyAMA0`
- **Baud rate**: 115200 (standard)
- **Kernel parameters**: `console=ttyAMA0,115200`
- **Autologin**: Configured via `/etc/inittab`

## Development

### Local Build Requirements

- Ubuntu 22.04 or similar Debian-based Linux
- 20GB+ free disk space
- 8GB+ RAM
- Build prerequisites:
  ```bash
  sudo apt-get install build-essential gcc git \
    python3 devscripts wget bzip2 libncurses-dev \
    libssl-dev fakeroot rsync cpio patch dtc \
    u-boot-tools dosfstools mtools genext2fs \
    qemu-user-static binfmt-support
  ```

### Customizing the Build

Edit `configs/exo_os_defconfig` to:
- Add/remove packages
- Change kernel configuration
- Modify filesystem layout
- Adjust memory/storage sizes

### Adding Packages

Use Buildroot's menuconfig:
```bash
cd buildroot
make menuconfig BR2_EXTERNAL=../external
```

## Troubleshooting

### VM Won't Boot

- Verify UEFI boot is enabled in VM settings
- Check that ISO is properly attached as boot device
- Ensure architecture is set to `aarch64`
- Try increasing memory to 2048 MB

### No Serial Console Output

- Verify Serial is enabled in VM settings
- Check serial device is set to `virtio`
- Try reconnecting to the VM
- Restart the VM

### SSH Connection Fails

- Verify port forwarding is configured
- Check SSH server is running: `ps aux | grep dropbear`
- Ensure firewall allows connections (if applicable)
- Try connecting from localhost first

### Slow Performance

This is expected! See "UTM SE Limitations" section above. Tips:
- Close other apps on iPhone
- Reduce VM memory if system is struggling
- Use serial console instead of display (less overhead)
- Be patient with operations

## Security Notes

- **Default password**: `exo` (CHANGE IMMEDIATELY!)
- **SSH**: Dropbear server runs on port 22
- **Root access**: Disabled by default
- **Updates**: No automatic updates; rebuild for security patches

## License

This project uses Buildroot, which is licensed under the GPL-2.0. Individual package licenses vary.

## References

- [Buildroot Documentation](https://buildroot.org/downloads/manual/manual.html)
- [UTM SE Documentation](https://docs.getutm.app/)
- [Buildroot 2025.02.20 LTS](https://buildroot.org/download.html)
- [UTM SE iOS Limitations](https://docs.getutm.app/installation/ios/)

## Contributing

Contributions welcome! Please:
1. Test changes locally before submitting
2. Update documentation for any config changes
3. Ensure builds remain reproducible
4. Document any UTM SE-specific considerations

## Support

For issues specific to:
- **Build process**: Open an issue in this repository
- **UTM SE**: See [UTM documentation](https://docs.getutm.app/)
- **Buildroot**: See [Buildroot documentation](https://buildroot.org/)

---

**Disclaimer**: This is a hobby project for educational purposes. While the build process is automated and tested via GitHub Actions, the resulting ISO has not been extensively tested on actual iPhone hardware due to the impracticality of automated testing on iOS devices. Use at your own risk.
