#!/bin/bash

# Script to set up build environment for NetHunter kernel for Galaxy Tab S8

set -e
echo "Setting up build environment for NetHunter kernel..."

# Create log directory
mkdir -p logs

# Update and install dependencies
echo "Installing required packages..."
sudo apt-get update
sudo apt-get install -y git ccache automake lzop bison gperf build-essential zip \
    curl zlib1g-dev g++-multilib python3-networkx libxml2-utils bzip2 libbz2-dev \
    libssl-dev libc6-dev-i386 lib32ncurses5-dev x11proto-core-dev libx11-dev \
    lib32z1-dev libgl1-mesa-dev libxml2-utils xsltproc unzip python3 python3-pip \
    gcc-aarch64-linux-gnu gcc-arm-linux-gnueabi libncurses-dev flex bc cpio \
    libelf-dev kmod dwarves

# Install additional Python dependencies
echo "Installing Python dependencies..."
pip3 install --user pylint pyyaml protobuf

# Create directory structure
mkdir -p {source,out,logs,nethunter-patches,tools}

# Set up environment variables
echo "Setting up environment variables..."
cat > env_setup.sh << 'EOF'
#!/bin/bash
export ARCH=arm64
export SUBARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export CROSS_COMPILE_ARM32=arm-linux-gnueabi-
export PATH=/usr/lib/ccache:$PATH
EOF

chmod +x env_setup.sh

# Download necessary tools for vendor_boot handling
echo "Downloading vendor_boot handling tools..."
cd tools
wget -O extract_vendor_boot.py https://raw.githubusercontent.com/lineageos/scripts/master/extract-vendor-boot-python3.py
wget -O repack_vendor_boot.py https://raw.githubusercontent.com/lineageos/scripts/master/repack-vendor-boot-python3.py
wget -O mkbootimg https://github.com/osm0sis/mkbootimg/raw/master/mkbootimg
chmod +x mkbootimg
cd ..

echo "Environment setup complete. Next, run ./build_kernel.sh to build the kernel."