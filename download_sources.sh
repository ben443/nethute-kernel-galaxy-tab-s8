#!/bin/bash

# Script to download kernel sources and NetHunter patches

set -e
echo "Downloading sources for NetHunter kernel build..."

# Create directories if they don't exist
mkdir -p {source,nethunter-patches,logs}

# Download Samsung kernel source for Galaxy Tab S8
echo "Downloading Samsung kernel source for Galaxy Tab S8..."
cd source
if [ ! -d "kernel" ]; then
    git clone https://github.com/LineageOS/android_kernel_samsung_sm8450 kernel
    cd kernel
    git checkout lineage-20 # For Android 12 compatibility
    cd ..
else
    echo "Kernel source already downloaded."
fi

# Download GKI 5.10 common tree
echo "Downloading GKI 5.10 common tree..."
if [ ! -d "common" ]; then
    git clone https://android.googlesource.com/kernel/common -b android12-5.10 common
else
    echo "GKI common tree already downloaded."
fi

# Download NetHunter patches
echo "Downloading NetHunter patches..."
cd ../nethunter-patches
if [ ! -f "0001-nethunter-patches.patch" ]; then
    # Download basic NetHunter patches
    wget -O 0001-nethunter-wireless.patch https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel/-/raw/master/patches/0001-wireless-patches.patch
    wget -O 0002-nethunter-hid.patch https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel/-/raw/master/patches/0002-hid-patches.patch
    wget -O 0003-nethunter-usb.patch https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel/-/raw/master/patches/0003-usb-patches.patch
else
    echo "NetHunter patches already downloaded."
fi

# Create NetHunter defconfig additions
echo "Creating NetHunter defconfig additions..."
cat > ../nethunter_defconfig << 'EOF'
# NetHunter wireless patches
CONFIG_CFG80211=y
CONFIG_CFG80211_WEXT=y
CONFIG_MAC80211=y
CONFIG_MAC80211_HAS_RC=y
CONFIG_MAC80211_RC_MINSTREL=y
CONFIG_MAC80211_RC_DEFAULT_MINSTREL=y
CONFIG_RFKILL=y
CONFIG_RFKILL_PM=y
CONFIG_RFKILL_INPUT=y

# NetHunter HID patches
CONFIG_HID=y
CONFIG_UHID=y
CONFIG_HID_GENERIC=y
CONFIG_USB_HID=y
CONFIG_HID_APPLE=y
CONFIG_HID_LOGITECH=y
CONFIG_HID_MAGICMOUSE=y
CONFIG_HID_MICROSOFT=y
CONFIG_HID_MULTITOUCH=y
CONFIG_HID_PLANTRONICS=y
CONFIG_HID_SONY=y

# NetHunter USB patches
CONFIG_USB_GADGET=y
CONFIG_USB_CONFIGFS=y
CONFIG_USB_CONFIGFS_F_FS=y
CONFIG_USB_CONFIGFS_F_ACC=y
CONFIG_USB_CONFIGFS_F_AUDIO_SRC=y
CONFIG_USB_CONFIGFS_UEVENT=y
CONFIG_USB_CONFIGFS_F_UAC2=y
CONFIG_USB_CONFIGFS_F_MIDI=y
CONFIG_USB_CONFIGFS_F_HID=y
CONFIG_USB_CONFIGFS_F_UVC=y
CONFIG_USB_CONFIGFS_F_RNDIS=y
CONFIG_USB_CONFIGFS_F_MTP=y
CONFIG_USB_CONFIGFS_F_PTP=y
CONFIG_USB_CONFIGFS_F_MASS_STORAGE=y

# Additional NetHunter requirements
CONFIG_INET=y
CONFIG_IP_MULTICAST=y
CONFIG_IP_ADVANCED_ROUTER=y
CONFIG_IP_MULTIPLE_TABLES=y
CONFIG_IP_ROUTE_MULTIPATH=y
CONFIG_IP_ROUTE_VERBOSE=y
CONFIG_IP_PNP=y
CONFIG_IP_PNP_DHCP=y
CONFIG_IP_PNP_BOOTP=y
CONFIG_IP_PNP_RARP=y
CONFIG_NET_IPIP=y
CONFIG_NET_IPGRE_DEMUX=y
CONFIG_NET_IPGRE=y
CONFIG_NET_IPGRE_BROADCAST=y
CONFIG_IP_MROUTE=y
CONFIG_IP_MROUTE_MULTIPLE_TABLES=y
CONFIG_IP_PIMSM_V1=y
CONFIG_IP_PIMSM_V2=y
CONFIG_SYN_COOKIES=y
CONFIG_INET_AH=y
CONFIG_INET_ESP=y
CONFIG_INET_IPCOMP=y
CONFIG_INET_DIAG=y
CONFIG_INET_UDP_DIAG=y
CONFIG_INET_RAW_DIAG=y
CONFIG_TCP_CONG_ADVANCED=y

# Wireless adapters support
CONFIG_RTL8187=y
CONFIG_ATH9K_HTC=y
CONFIG_RTL8XXXU=y
CONFIG_RTL8192CU=y
CONFIG_RT2800USB=y
CONFIG_RT2800USB_RT3573=y
CONFIG_RT2800USB_RT53XX=y
CONFIG_RT2800USB_RT55XX=y
CONFIG_RT2800USB_UNKNOWN=y
EOF

echo "Source download complete."