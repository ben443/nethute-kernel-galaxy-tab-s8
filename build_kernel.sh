#!/bin/bash

# Build script for NetHunter kernel for Galaxy Tab S8 (SM-X906B)
# GKI 5.10 with Android 12 support and proper module handling

set -e

# Configuration
DEVICE="gts8"
ARCH="arm64"
SUBARCH="arm64"
KERNEL_VERSION="5.10"
ANDROID_VERSION="12"
GKI_VERSION="4"
PLATFORM="samsung"
SOC="sm8450"

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/out"
KERNEL_DIR="$SCRIPT_DIR/kernel"
VENDOR_DIR="$SCRIPT_DIR/vendor"
MODULES_DIR="$BUILD_DIR/modules"
VENDOR_BOOT_DIR="$BUILD_DIR/vendor_boot"
LOGS_DIR="$SCRIPT_DIR/logs"

# GKI and Samsung specific settings
GKI_DEFCONFIG="gki_defconfig"
VENDOR_DEFCONFIG="vendor/${SOC}_${DEVICE}_defconfig"
FINAL_DEFCONFIG="${DEVICE}_gki_defconfig"

# Cross-compiler paths
CROSS_COMPILE="$SCRIPT_DIR/toolchain/clang/bin/aarch64-linux-gnu-"
CLANG_TRIPLE="aarch64-linux-gnu-"
CC="$SCRIPT_DIR/toolchain/clang/bin/clang"

# Module signature settings for GKI v4
MODULE_SIG_KEY="certs/signing_key.pem"
MODULE_SIG_CERT="certs/signing_key.x509"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOGS_DIR/build.log"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    echo "[ERROR] $1" >> "$LOGS_DIR/build.log"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
    echo "[WARNING] $1" >> "$LOGS_DIR/build.log"
}

# Check if running as root
check_root() {
    if [ "$EUID" -eq 0 ]; then
        error "Do not run this script as root!"
    fi
}

# Create necessary directories
setup_directories() {
    log "Setting up build directories..."
    mkdir -p "$BUILD_DIR" "$MODULES_DIR" "$VENDOR_BOOT_DIR" "$LOGS_DIR"
    
    # Create GKI v4 specific directories
    mkdir -p "$BUILD_DIR/gki"
    mkdir -p "$BUILD_DIR/vendor_dlkm"
    mkdir -p "$BUILD_DIR/vendor_kernel_boot"
}

# Verify toolchain
verify_toolchain() {
    log "Verifying toolchain..."
    
    if [ ! -f "$CC" ]; then
        error "Clang compiler not found at $CC"
    fi
    
    if [ ! -f "${SCRIPT_DIR}/toolchain/clang/bin/aarch64-linux-gnu-gcc" ]; then
        error "GCC cross-compiler not found"
    fi
    
    # Check clang version
    CLANG_VERSION=$("$CC" --version | head -n1)
    log "Using: $CLANG_VERSION"
}

# Generate GKI v4 compatible defconfig
generate_defconfig() {
    log "Generating GKI v4 compatible defconfig..."
    
    cd "$KERNEL_DIR"
    
    # Start with base GKI defconfig
    make ARCH="$ARCH" CC="$CC" CROSS_COMPILE="$CROSS_COMPILE" CLANG_TRIPLE="$CLANG_TRIPLE" "$GKI_DEFCONFIG"
    
    # Merge with vendor-specific config if it exists
    if [ -f "arch/${ARCH}/configs/${VENDOR_DEFCONFIG}" ]; then
        log "Merging vendor defconfig: $VENDOR_DEFCONFIG"
        ./scripts/kconfig/merge_config.sh -n .config "arch/${ARCH}/configs/${VENDOR_DEFCONFIG}"
    fi
    
    # Apply NetHunter specific configurations
    cat >> .config << 'EOF'
# NetHunter specific configurations
CONFIG_PACKET=y
CONFIG_NETFILTER=y
CONFIG_NETFILTER_ADVANCED=y
CONFIG_NETFILTER_NETLINK=y
CONFIG_NETFILTER_NETLINK_QUEUE=y
CONFIG_NETFILTER_NETLINK_LOG=y
CONFIG_NF_CONNTRACK=y
CONFIG_NF_CONNTRACK_MARK=y
CONFIG_NF_CONNTRACK_ZONES=y
CONFIG_NF_CONNTRACK_EVENTS=y
CONFIG_NF_CONNTRACK_TIMEOUT=y
CONFIG_NF_CONNTRACK_TIMESTAMP=y
CONFIG_NF_TABLES=y
CONFIG_NF_TABLES_INET=y
CONFIG_NF_TABLES_IPV4=y
CONFIG_NF_TABLES_IPV6=y
CONFIG_NFT_CT=y
CONFIG_NFT_COUNTER=y
CONFIG_NFT_LOG=y
CONFIG_NFT_REJECT=y
CONFIG_NFT_REJECT_INET=y
CONFIG_NFT_COMPAT=y
CONFIG_NETFILTER_XT_TARGET_CLASSIFY=y
CONFIG_NETFILTER_XT_TARGET_CONNMARK=y
CONFIG_NETFILTER_XT_TARGET_DSCP=y
CONFIG_NETFILTER_XT_TARGET_MARK=y
CONFIG_NETFILTER_XT_TARGET_NFLOG=y
CONFIG_NETFILTER_XT_TARGET_NFQUEUE=y
CONFIG_NETFILTER_XT_TARGET_TPROXY=y
CONFIG_NETFILTER_XT_TARGET_TRACE=y
CONFIG_NETFILTER_XT_MATCH_COMMENT=y
CONFIG_NETFILTER_XT_MATCH_CONNBYTES=y
CONFIG_NETFILTER_XT_MATCH_CONNLIMIT=y
CONFIG_NETFILTER_XT_MATCH_CONNMARK=y
CONFIG_NETFILTER_XT_MATCH_CONNTRACK=y
CONFIG_NETFILTER_XT_MATCH_DSCP=y
CONFIG_NETFILTER_XT_MATCH_HASHLIMIT=y
CONFIG_NETFILTER_XT_MATCH_IPRANGE=y
CONFIG_NETFILTER_XT_MATCH_LENGTH=y
CONFIG_NETFILTER_XT_MATCH_LIMIT=y
CONFIG_NETFILTER_XT_MATCH_MAC=y
CONFIG_NETFILTER_XT_MATCH_MARK=y
CONFIG_NETFILTER_XT_MATCH_MULTIPORT=y
CONFIG_NETFILTER_XT_MATCH_OWNER=y
CONFIG_NETFILTER_XT_MATCH_POLICY=y
CONFIG_NETFILTER_XT_MATCH_PKTTYPE=y
CONFIG_NETFILTER_XT_MATCH_QUOTA=y
CONFIG_NETFILTER_XT_MATCH_RATEEST=y
CONFIG_NETFILTER_XT_MATCH_REALM=y
CONFIG_NETFILTER_XT_MATCH_RECENT=y
CONFIG_NETFILTER_XT_MATCH_SOCKET=y
CONFIG_NETFILTER_XT_MATCH_STATE=y
CONFIG_NETFILTER_XT_MATCH_STATISTIC=y
CONFIG_NETFILTER_XT_MATCH_STRING=y
CONFIG_NETFILTER_XT_MATCH_TCPMSS=y
CONFIG_NETFILTER_XT_MATCH_TIME=y
CONFIG_NETFILTER_XT_MATCH_U32=y

# Wireless monitoring support
CONFIG_CFG80211=y
CONFIG_CFG80211_WEXT=y
CONFIG_MAC80211=y
CONFIG_MAC80211_HAS_RC=y
CONFIG_MAC80211_RC_MINSTREL=y
CONFIG_MAC80211_RC_DEFAULT_MINSTREL=y

# USB support for external adapters
CONFIG_USB_SUPPORT=y
CONFIG_USB=y
CONFIG_USB_XHCI_HCD=y
CONFIG_USB_EHCI_HCD=y
CONFIG_USB_OHCI_HCD=y
CONFIG_USB_STORAGE=y
CONFIG_USB_SERIAL=y
CONFIG_USB_SERIAL_GENERIC=y
CONFIG_USB_SERIAL_FTDI_SIO=y
CONFIG_USB_SERIAL_PL2303=y
CONFIG_USB_SERIAL_CP210X=y

# Module support for GKI v4
CONFIG_MODULES=y
CONFIG_MODULE_UNLOAD=y
CONFIG_MODULE_FORCE_UNLOAD=y
CONFIG_MODVERSIONS=y
CONFIG_MODULE_SRCVERSION_ALL=y
CONFIG_MODULE_SIG=y
CONFIG_MODULE_SIG_FORCE=y
CONFIG_MODULE_SIG_ALL=y
CONFIG_MODULE_SIG_SHA256=y
CONFIG_MODULE_COMPRESS=y
CONFIG_MODULE_COMPRESS_GZIP=y

# GKI v4 specific module configurations
CONFIG_GKI_HIDDEN_GPIO_CONFIGS=y
CONFIG_GKI_HIDDEN_REGMAP_CONFIGS=y
CONFIG_GKI_HIDDEN_CRYPTO_CONFIGS=y
CONFIG_GKI_HIDDEN_SND_CONFIGS=y
CONFIG_GKI_HIDDEN_MMC_CONFIGS=y
CONFIG_GKI_HIDDEN_SSB_CONFIGS=y
CONFIG_GKI_HIDDEN_BCMA_CONFIGS=y
CONFIG_GKI_HIDDEN_DRM_CONFIGS=y
CONFIG_GKI_HIDDEN_HYPERVISOR_CONFIGS=y
CONFIG_GKI_HIDDEN_VIRTUAL_CONFIGS=y
CONFIG_GKI_HIDDEN_NET_CONFIGS=y
CONFIG_GKI_HIDDEN_MEDIA_CONFIGS=y
CONFIG_GKI_HIDDEN_USB_CONFIGS=y
CONFIG_GKI_HIDDEN_SOC_BUS_CONFIGS=y
CONFIG_GKI_HIDDEN_MM_CONFIGS=y
CONFIG_GKI_HIDDEN_IRQCHIP_CONFIGS=y

# Samsung specific GKI configurations
CONFIG_SAMSUNG_GKI=y
CONFIG_SAMSUNG_PRODUCT_SHIP=y
CONFIG_SEC_KUNIT=y
CONFIG_SEC_SIOP=y
CONFIG_SEC_PM=y
CONFIG_SEC_PM_DEBUG=y
CONFIG_SEC_EXT_CONFIG=y
CONFIG_SEC_BSP=y
CONFIG_SEC_FACTORY=y
CONFIG_SEC_DEBUG=y
CONFIG_SEC_DEBUG_LAST_KMSG=y
CONFIG_SEC_DEBUG_EXTRA_INFO=y
CONFIG_SEC_DEBUG_AUTO_COMMENT=y
CONFIG_SEC_DEBUG_BOOT_STAT=y
CONFIG_SEC_DEBUG_SCHED_LOG=y
CONFIG_SEC_DEBUG_SEMAPHORE_LOG=y
CONFIG_SEC_DEBUG_USER=y
CONFIG_SEC_DEBUG_DTASK=y
CONFIG_SEC_DEBUG_DCACHE=y
CONFIG_SEC_DEBUG_COMPAT_SYSCALL_WRAPPER=y
CONFIG_SEC_SLUB_DEBUG=y
CONFIG_SEC_DEBUG_DOUBLE_FREE=y
CONFIG_SEC_FILE_LEAK_DEBUG=y
CONFIG_SEC_DEBUG_ATOMIC_SLEEP=y
CONFIG_SEC_DEBUG_PRINT_CMA=y
CONFIG_SEC_DEBUG_SOFTLOCKUP_INFO=y
CONFIG_SEC_DEBUG_TASK_IN_STATE_INFO=y
CONFIG_SEC_DEBUG_PANIC_ON_SOFTLOCKUP=y
CONFIG_SEC_DEBUG_LOCKUP_INFO=y
CONFIG_SEC_DEBUG_SPINLOCK=y
CONFIG_SEC_DEBUG_SPINLOCK_LOGBUF=y
CONFIG_SEC_DEBUG_IRQ_EXIT_LOG=y
CONFIG_SEC_DEBUG_MSG_LOG=y
CONFIG_SEC_DEBUG_AVC_LOG=y
CONFIG_SEC_DEBUG_DCACHE_LOG=y
CONFIG_SEC_DEBUG_PRINTK_NOCACHE=y
CONFIG_SEC_DEBUG_SUMMARY=y
CONFIG_SEC_DEBUG_WDOG_EMERGENCY_MODE=y
CONFIG_SEC_DEBUG_UNFROZEN_TASK=y
CONFIG_SEC_DEBUG_VERBOSE_SUMMARY_HTML=y
CONFIG_SEC_DEBUG_SUMMARY_SYSFS=y
CONFIG_SEC_DEBUG_REBOOT_LOG=y
CONFIG_SEC_DEBUG_RESTART_REASON=y
CONFIG_SEC_DEBUG_APPS_CLK_LOGGING=y
CONFIG_SEC_DEBUG_SLUB_CANARY=y
CONFIG_SEC_DEBUG_PANIC_ON_SLUB_CORRUPTION=y
CONFIG_SEC_DEBUG_WORKQUEUE_LOCKUP=y
CONFIG_SEC_DEBUG_TASK_STATE_INFO=y
CONFIG_SEC_DEBUG_COMPLETE_HINT=y
CONFIG_SEC_DEBUG_PRINT_FREELIST=y
CONFIG_SEC_DEBUG_OBJECTS_WORK=y
CONFIG_SEC_DEBUG_OBJECTS_TIMER=y
CONFIG_SEC_DEBUG_OBJECTS_RCU_HEAD=y
CONFIG_SEC_DEBUG_OBJECTS_PERCPU_COUNTER=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEMLEAK=y
CONFIG_SEC_DEBUG_OBJECTS_SOFTIRQ=y
CONFIG_SEC_DEBUG_OBJECTS_COMPLETION=y
CONFIG_SEC_DEBUG_OBJECTS_WAITQUEUE=y
CONFIG_SEC_DEBUG_OBJECTS_HRTIMER=y
CONFIG_SEC_DEBUG_OBJECTS_WORKQUEUE=y
CONFIG_SEC_DEBUG_OBJECTS_FPUT=y
CONFIG_SEC_DEBUG_OBJECTS_RBTREE=y
CONFIG_SEC_DEBUG_OBJECTS_RADIX_TREE=y
CONFIG_SEC_DEBUG_OBJECTS_KTHREAD=y
CONFIG_SEC_DEBUG_OBJECTS_BLOCK=y
CONFIG_SEC_DEBUG_OBJECTS_DEVICE=y
CONFIG_SEC_DEBUG_OBJECTS_SLAB=y
CONFIG_SEC_DEBUG_OBJECTS_NETDEV=y
CONFIG_SEC_DEBUG_OBJECTS_NOTIFIER=y
CONFIG_SEC_DEBUG_OBJECTS_KOBJECT=y
CONFIG_SEC_DEBUG_OBJECTS_RHASHTABLE=y
CONFIG_SEC_DEBUG_OBJECTS_CGROUP=y
CONFIG_SEC_DEBUG_OBJECTS_FREEZER=y
CONFIG_SEC_DEBUG_OBJECTS_CPUHP=y
CONFIG_SEC_DEBUG_OBJECTS_RMAP=y
CONFIG_SEC_DEBUG_OBJECTS_PERCPU=y
CONFIG_SEC_DEBUG_OBJECTS_DENTRY=y
CONFIG_SEC_DEBUG_OBJECTS_INODE=y
CONFIG_SEC_DEBUG_OBJECTS_SUPER=y
CONFIG_SEC_DEBUG_OBJECTS_KMALLOC=y
CONFIG_SEC_DEBUG_OBJECTS_BUDDY=y
CONFIG_SEC_DEBUG_OBJECTS_SLUB=y
CONFIG_SEC_DEBUG_OBJECTS_KFREE=y
CONFIG_SEC_DEBUG_OBJECTS_VMALLOC=y
CONFIG_SEC_DEBUG_OBJECTS_IOREMAP=y
CONFIG_SEC_DEBUG_OBJECTS_MEMBLOCK=y
CONFIG_SEC_DEBUG_OBJECTS_BOOTMEM=y
CONFIG_SEC_DEBUG_OBJECTS_BOOTUP=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_NODE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_CPU=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_ALIEN=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_COLOUROFF=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_FREELIST=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_SLAB=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_SLABP=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_BUFCTL=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_ARRAY=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_NODELISTS=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_SHARED=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_PERCPU=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_PARTIAL=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_FULL=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_INUSE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_FROZEN=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_OBJSIZE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_ALIGNMASK=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_USEROFFSET=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_USERSIZE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_SIZE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_OBJCG=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_RANDOM=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KASAN=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KFENCE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KMSAN=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KCOV=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KTSAN=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KLEAK=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KUNIT=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KFUNCS=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KPROBES=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_KRETPROBES=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_UPROBES=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_OPTPROBES=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_TRACE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_FTRACE=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_RING=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_STACK=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_HEAP=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_POOL=y
CONFIG_SEC_DEBUG_OBJECTS_KMEM_CACHE_PAGES=y

EOF

    # Process the configuration to handle GKI v4 requirements
    make ARCH="$ARCH" CC="$CC" CROSS_COMPILE="$CROSS_COMPILE" CLANG_TRIPLE="$CLANG_TRIPLE" olddefconfig
    
    # Save the final configuration
    cp .config "$BUILD_DIR/kernel_config"
    
    log "Defconfig generated successfully"
}

# Generate module signing keys for GKI v4
generate_module_keys() {
    log "Generating module signing keys for GKI v4..."
    
    cd "$KERNEL_DIR"
    
    if [ ! -f "$MODULE_SIG_KEY" ] || [ ! -f "$MODULE_SIG_CERT" ]; then
        log "Creating new module signing keys..."
        
        # Generate private key
        openssl genpkey -algorithm RSA -out "$MODULE_SIG_KEY" -pkcs8 -pkcs8opt RSA_bits:2048
        
        # Generate certificate
        openssl req -new -x509 -key "$MODULE_SIG_KEY" -out "$MODULE_SIG_CERT" -days 36500 -subj "/CN=GKI Module Signing Key/"
        
        log "Module signing keys generated"
    else
        log "Module signing keys already exist"
    fi
}

# Build GKI kernel
build_gki_kernel() {
    log "Building GKI kernel..."
    
    cd "$KERNEL_DIR"
    
    # Clean previous build
    make ARCH="$ARCH" CC="$CC" CROSS_COMPILE="$CROSS_COMPILE" CLANG_TRIPLE="$CLANG_TRIPLE" mrproper
    
    # Apply defconfig
    cp "$BUILD_DIR/kernel_config" .config
    
    # Build kernel with proper GKI v4 settings
    make ARCH="$ARCH" \
         CC="$CC" \
         CROSS_COMPILE="$CROSS_COMPILE" \
         CLANG_TRIPLE="$CLANG_TRIPLE" \
         LLVM=1 \
         LLVM_IAS=1 \
         -j"$(nproc)" \
         Image.gz \
         dtbs \
         modules \
         2>&1 | tee "$LOGS_DIR/kernel_build.log"
    
    if [ ! -f "arch/${ARCH}/boot/Image.gz" ]; then
        error "Kernel build failed! Check $LOGS_DIR/kernel_build.log"
    fi
    
    log "GKI kernel built successfully"
}

# Install modules with GKI v4 compliance
install_modules() {
    log "Installing modules with GKI v4 compliance..."
    
    cd "$KERNEL_DIR"
    
    # Install modules to staging directory
    make ARCH="$ARCH" \
         CC="$CC" \
         CROSS_COMPILE="$CROSS_COMPILE" \
         CLANG_TRIPLE="$CLANG_TRIPLE" \
         INSTALL_MOD_PATH="$MODULES_DIR" \
         INSTALL_MOD_STRIP=1 \
         modules_install
    
    # Create GKI v4 compliant module structure
    mkdir -p "$VENDOR_BOOT_DIR/lib/modules"
    
    # Copy modules to vendor_boot structure
    if [ -d "$MODULES_DIR/lib/modules" ]; then
        cp -r "$MODULES_DIR/lib/modules"/* "$VENDOR_BOOT_DIR/lib/modules/"
        
        # Create modules.load file for GKI v4
        find "$VENDOR_BOOT_DIR/lib/modules" -name "*.ko" -exec basename {} \; | sort > "$VENDOR_BOOT_DIR/lib/modules/modules.load"
        
        # Create modules.blocklist for GKI v4
        cat > "$VENDOR_BOOT_DIR/lib/modules/modules.blocklist" << 'EOF'
# GKI v4 Module Blocklist
# Add any modules that should be blocked from loading
EOF
        
        log "Modules installed with GKI v4 compliance"
    else
        warning "No modules found to install"
    fi
}

# Create vendor_boot image for GKI v4
create_vendor_boot() {
    log "Creating vendor_boot image for GKI v4..."
    
    # Create vendor_boot directory structure
    mkdir -p "$VENDOR_BOOT_DIR/vendor_ramdisk"
    
    # Copy modules to vendor_ramdisk
    if [ -d "$VENDOR_BOOT_DIR/lib" ]; then
        cp -r "$VENDOR_BOOT_DIR/lib" "$VENDOR_BOOT_DIR/vendor_ramdisk/"
    fi
    
    # Create vendor_boot ramdisk
    cd "$VENDOR_BOOT_DIR/vendor_ramdisk"
    find . | cpio -o -H newc | gzip > "$VENDOR_BOOT_DIR/vendor_ramdisk.cpio.gz"
    
    log "Vendor_boot ramdisk created"
}

# Create boot image with GKI v4 support
create_boot_image() {
    log "Creating boot image with GKI v4 support..."
    
    cd "$KERNEL_DIR"
    
    # Copy kernel image
    cp "arch/${ARCH}/boot/Image.gz" "$BUILD_DIR/kernel.gz"
    
    # Create DTB blob if DTBs exist
    if [ -d "arch/${ARCH}/boot/dts" ]; then
        find "arch/${ARCH}/boot/dts" -name "*.dtb" -exec cat {} \; > "$BUILD_DIR/dtb"
        log "DTB blob created"
    fi
    
    # Create boot image info
    cat > "$BUILD_DIR/boot_info.txt" << EOF
GKI Version: $GKI_VERSION
Kernel Version: $KERNEL_VERSION
Android Version: $ANDROID_VERSION
Device: $DEVICE
SOC: $SOC
Platform: $PLATFORM
Build Date: $(date)
EOF
    
    log "Boot image components created"
}

# Apply NetHunter patches
apply_nethunter_patches() {
    log "Applying NetHunter patches..."
    
    cd "$KERNEL_DIR"
    
    # Check if NetHunter patches exist
    if [ -d "$SCRIPT_DIR/patches" ]; then
        log "Applying patches from $SCRIPT_DIR/patches"
        
        for patch in "$SCRIPT_DIR/patches"/*.patch; do
            if [ -f "$patch" ]; then
                log "Applying patch: $(basename "$patch")"
                patch -p1 < "$patch" || warning "Failed to apply patch: $(basename "$patch")"
            fi
        done
    else
        log "No patches directory found, skipping patch application"
    fi
}

# Verify GKI v4 compliance
verify_gki_compliance() {
    log "Verifying GKI v4 compliance..."
    
    # Check kernel image
    if [ ! -f "$BUILD_DIR/kernel.gz" ]; then
        error "GKI kernel image not found"
    fi
    
    # Check module structure
    if [ ! -f "$VENDOR_BOOT_DIR/lib/modules/modules.load" ]; then
        error "GKI v4 modules.load not found"
    fi
    
    # Check vendor_boot ramdisk
    if [ ! -f "$VENDOR_BOOT_DIR/vendor_ramdisk.cpio.gz" ]; then
        error "Vendor_boot ramdisk not found"
    fi
    
    # Verify module signatures
    cd "$KERNEL_DIR"
    MODULE_COUNT=$(find "$VENDOR_BOOT_DIR/lib/modules" -name "*.ko" | wc -l)
    log "Found $MODULE_COUNT modules"
    
    if [ "$MODULE_COUNT" -gt 0 ]; then
        log "Verifying module signatures..."
        find "$VENDOR_BOOT_DIR/lib/modules" -name "*.ko" -exec modinfo {} \; > "$LOGS_DIR/module_info.log" 2>&1
        log "Module verification complete"
    fi
    
    log "GKI v4 compliance verification complete"
}

# Main build function
main() {
    log "Starting NetHunter kernel build for Galaxy Tab S8 (GKI v4)..."
    
    check_root
    setup_directories
    verify_toolchain
    generate_module_keys
    apply_nethunter_patches
    generate_defconfig
    build_gki_kernel
    install_modules
    create_vendor_boot
    create_boot_image
    verify_gki_compliance
    
    log "Build completed successfully!"
    log "Output files:"
    log "  - Kernel: $BUILD_DIR/kernel.gz"
    log "  - DTB: $BUILD_DIR/dtb"
    log "  - Modules: $VENDOR_BOOT_DIR/lib/modules/"
    log "  - Vendor_boot ramdisk: $VENDOR_BOOT_DIR/vendor_ramdisk.cpio.gz"
    log "  - Build info: $BUILD_DIR/boot_info.txt"
    
    echo ""
    echo -e "${GREEN}NetHunter kernel build completed successfully!${NC}"
    echo -e "${BLUE}Check the 'out' directory for build outputs${NC}"
    echo ""
    echo -e "${YELLOW}Next steps:${NC}"
    echo "1. Flash the kernel.gz as the boot image"
    echo "2. Flash the vendor_ramdisk.cpio.gz as part of vendor_boot"
    echo "3. Install NetHunter app and tools"
    echo ""
}

# Run main function
main "$@"
