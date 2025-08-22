# NetHunter Kernel Build for Galaxy Tab S8

This project contains scripts and configuration to build a NetHunter-compatible kernel for the Samsung Galaxy Tab S8 (SM8450, GTS8) using the GKI 5.10 kernel for Android 12.

## Prerequisites

- Ubuntu 20.04 or later (recommended)
- At least 50GB of free disk space
- At least 16GB RAM recommended
- Required packages installed (will be handled by the setup script)

## Setup

1. Run the setup script to install necessary dependencies:
   ```
   ./setup_environment.sh
   ```

2. Obtain the original vendor_boot.img from your device or from the stock firmware:
   ```
   # Using adb (if device is booted):
   adb shell dd if=/dev/block/bootdevice/by-name/vendor_boot of=/sdcard/vendor_boot.img
   adb pull /sdcard/vendor_boot.img out/vendor_boot/
   
   # Or extract it from firmware using tools like payload-dumper
   ```

3. Build the kernel:
   ```
   ./build_kernel.sh
   ```

4. The compiled kernel and vendor_boot images will be available in the `out` directory, with a flashable zip at `out/nethunter_kernel_gts8.zip`.

## Important Notes on vendor_boot Partition

The Galaxy Tab S8 uses a split boot configuration with:
- boot.img: Contains the kernel
- vendor_boot.img: Contains vendor ramdisk and device tree blobs (DTBs)

Both partitions need to be modified for the kernel to work properly.

## Configuration

The build process uses the following:
- Galaxy Tab S8 (SM8450/GTS8) defconfig
- NetHunter patches for additional functionality
- GKI 5.10 kernel base compatible with Android 12

## Flashing

You can flash the kernel using:
- The generated flashable zip with a custom recovery
- Fastboot (if bootloader is unlocked):
  ```
  fastboot flash boot out/boot.img
  fastboot flash vendor_boot out/new_vendor_boot.img
  ```

## Troubleshooting

If you encounter any issues during the build process, check the logs in the `logs` directory.

Common issues:
- Missing original vendor_boot.img in out/vendor_boot directory
- Incompatible vendor_boot.img (ensure it matches your device variant)
- Patch failures (check logs/build.log)