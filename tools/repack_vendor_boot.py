#!/usr/bin/env python3
# Copyright (C) 2022 The LineageOS Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

import os
import sys
import struct
import argparse
import tempfile
import shutil
import subprocess

def repack_vendor_boot(args):
    """Repack vendor_boot.img from components."""
    
    vendor_boot_path = args.vendor_boot
    vendor_ramdisk_dir = args.vendor_ramdisk
    dtb_dir = args.dtb
    vendor_boot_out = args.vendor_boot_out
    
    # Read the original vendor_boot.img file to get the header
    with open(vendor_boot_path, 'rb') as f:
        data = f.read()
    
    # Parse the vendor_boot header
    header_size = struct.calcsize('<8sIIIIIIIIIIII16s16s16s')
    header = struct.unpack('<8sIIIIIIIIIIII16s16s16s', data[:header_size])
    
    magic = header[0]
    if magic != b'VNDRBOOT':
        print(f"Error: Invalid vendor_boot.img file. Magic: {magic}")
        sys.exit(1)
    
    header_version = header[1]
    page_size = header[2]
    kernel_addr = header[3]
    ramdisk_addr = header[4]
    ramdisk_size = header[5]
    cmdline_size = header[6]
    vendor_ramdisk_size = header[7]
    cmdline = header[12]
    name = header[13]
    dtb_addr = header[11]
    
    # Create temporary directory for the work
    temp_dir = tempfile.mkdtemp()
    
    try:
        # Package the vendor ramdisk
        vendor_ramdisk_cpio = os.path.join(temp_dir, 'vendor_ramdisk.cpio')
        vendor_ramdisk_cpio_gz = os.path.join(temp_dir, 'vendor_ramdisk.cpio.gz')
        
        # Change to the vendor_ramdisk directory and create the cpio archive
        original_dir = os.getcwd()
        os.chdir(vendor_ramdisk_dir)
        
        # Find all files and create cpio archive
        file_list = subprocess.check_output("find . -type f -o -type l | sort", shell=True).decode().strip().split('\n')
        with open(vendor_ramdisk_cpio, 'wb') as f:
            for file in file_list:
                if file and file != './':
                    subprocess.run(f'echo "{file[2:]}" | cpio -o -H newc -D . >> {vendor_ramdisk_cpio}', shell=True)
        
        # Compress the cpio archive
        subprocess.run(f'gzip -9 < {vendor_ramdisk_cpio} > {vendor_ramdisk_cpio_gz}', shell=True)
        
        # Return to original directory
        os.chdir(original_dir)
        
        # Get the new vendor_ramdisk size
        new_vendor_ramdisk_size = os.path.getsize(vendor_ramdisk_cpio_gz)
        
        # Get DTB size if DTB directory is provided
        dtb_img_path = os.path.join(dtb_dir, 'dtb.img') if dtb_dir else None
        new_dtb_size = os.path.getsize(dtb_img_path) if dtb_img_path and os.path.exists(dtb_img_path) else 0
        
        # Calculate the new vendor_boot.img size
        new_vendor_boot_size = (
            header_size +  # Header
            ((new_vendor_ramdisk_size + page_size - 1) // page_size) * page_size +  # Aligned vendor ramdisk
            ((new_dtb_size + page_size - 1) // page_size) * page_size  # Aligned DTB
        )
        
        # Create the new vendor_boot.img file
        with open(vendor_boot_out, 'wb') as f:
            # Write the header with updated sizes
            new_header = struct.pack(
                '<8sIIIIIIIIIIII16s16s16s',
                magic, header_version, page_size, kernel_addr, ramdisk_addr,
                ramdisk_size, cmdline_size, new_vendor_ramdisk_size, header[8],
                header[9], new_dtb_size, dtb_addr, header_size,
                cmdline, name, header[15]
            )
            f.write(new_header)
            
            # Pad to page boundary
            padding_size = page_size - (header_size % page_size) if header_size % page_size != 0 else 0
            f.write(b'\0' * padding_size)
            
            # Write the vendor ramdisk
            with open(vendor_ramdisk_cpio_gz, 'rb') as ramdisk_file:
                f.write(ramdisk_file.read())
            
            # Pad to page boundary
            padding_size = page_size - (new_vendor_ramdisk_size % page_size) if new_vendor_ramdisk_size % page_size != 0 else 0
            f.write(b'\0' * padding_size)
            
            # Write the DTB if provided
            if dtb_img_path and os.path.exists(dtb_img_path):
                with open(dtb_img_path, 'rb') as dtb_file:
                    f.write(dtb_file.read())
                
                # Pad to page boundary
                padding_size = page_size - (new_dtb_size % page_size) if new_dtb_size % page_size != 0 else 0
                f.write(b'\0' * padding_size)
        
        print(f"Created new vendor_boot.img at {vendor_boot_out}")
    
    finally:
        # Clean up the temporary directory
        shutil.rmtree(temp_dir)

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Repack vendor_boot.img')
    parser.add_argument('--vendor_boot', required=True, help='Path to the original vendor_boot.img file')
    parser.add_argument('--vendor_ramdisk', required=True, help='Directory containing the vendor ramdisk files')
    parser.add_argument('--dtb', help='Directory containing the DTB files')
    parser.add_argument('--vendor_boot_out', required=True, help='Output path for the new vendor_boot.img')
    
    args = parser.parse_args()
    repack_vendor_boot(args)