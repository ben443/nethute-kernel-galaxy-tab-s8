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
import tempfile
import shutil

def extract_vendor_boot(vendor_boot_path, output_dir):
    """Extract vendor_boot.img to the specified output directory."""
    
    # Create the output directory if it doesn't exist
    os.makedirs(output_dir, exist_ok=True)
    
    # Read the vendor_boot.img file
    with open(vendor_boot_path, 'rb') as f:
        data = f.read()
    
    # Parse the vendor_boot header
    header_size = struct.calcsize('<8sIIIIIIIIIIII16s16s16s')
    header = struct.unpack('<8sIIIIIIIIIIII16s16s16s', data[:header_size])
    
    magic = header[0]
    if magic != b'VNDRBOOT':
        print(f"Error: Invalid vendor_boot.img file. Magic: {magic}")
        sys.exit(1)
    
    page_size = header[2]
    kernel_addr = header[3]
    ramdisk_addr = header[4]
    ramdisk_size = header[5]
    vendor_ramdisk_size = header[7]
    dtb_size = header[10]
    dtb_addr = header[11]
    
    # Extract the vendor ramdisk
    vendor_ramdisk_offset = page_size
    with open(os.path.join(output_dir, 'vendor_ramdisk.cpio.gz'), 'wb') as f:
        f.write(data[vendor_ramdisk_offset:vendor_ramdisk_offset + vendor_ramdisk_size])
    
    # Extract the DTB
    dtb_offset = (vendor_ramdisk_offset + vendor_ramdisk_size + page_size - 1) & ~(page_size - 1)
    if dtb_size > 0:
        with open(os.path.join(output_dir, 'dtb.img'), 'wb') as f:
            f.write(data[dtb_offset:dtb_offset + dtb_size])
    
    # Create vendor_ramdisk directory and extract its contents
    vendor_ramdisk_dir = os.path.join(output_dir, 'vendor_ramdisk')
    os.makedirs(vendor_ramdisk_dir, exist_ok=True)
    
    # Extract the vendor ramdisk using cpio
    temp_dir = tempfile.mkdtemp()
    try:
        temp_ramdisk = os.path.join(temp_dir, 'vendor_ramdisk.cpio.gz')
        with open(temp_ramdisk, 'wb') as f:
            f.write(data[vendor_ramdisk_offset:vendor_ramdisk_offset + vendor_ramdisk_size])
        
        # Change to the vendor_ramdisk directory
        os.chdir(vendor_ramdisk_dir)
        
        # Extract the gzip compressed cpio archive
        os.system(f'gzip -dc {temp_ramdisk} | cpio -idm')
    finally:
        # Clean up the temporary directory
        shutil.rmtree(temp_dir)
    
    # Create dtb directory and extract its contents if dtb.img exists
    dtb_img_path = os.path.join(output_dir, 'dtb.img')
    if os.path.exists(dtb_img_path):
        dtb_dir = os.path.join(output_dir, 'dtb')
        os.makedirs(dtb_dir, exist_ok=True)
        
        # Extract DTB using dtc (device tree compiler)
        os.system(f'mkdir -p {dtb_dir}/vendor')
        os.system(f'cp {dtb_img_path} {dtb_dir}/dtb.img')
    
    print(f"Vendor boot image extracted to {output_dir}")
    print(f"Vendor ramdisk contents in {vendor_ramdisk_dir}")
    if dtb_size > 0:
        print(f"DTB image saved to {dtb_img_path}")

if __name__ == '__main__':
    if len(sys.argv) < 3:
        print("Usage: python extract_vendor_boot.py <vendor_boot.img> <output_dir>")
        sys.exit(1)
    
    vendor_boot_path = sys.argv[1]
    output_dir = sys.argv[2]
    
    extract_vendor_boot(vendor_boot_path, output_dir)