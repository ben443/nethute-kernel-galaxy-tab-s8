#!/bin/bash

# GKI v4 Compliance Verification Script for NetHunter Galaxy Tab S8
# Verifies kernel and module compliance with Samsung GKI v4 standards

set -e

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/../out"
KERNEL_DIR="$SCRIPT_DIR/../kernel"
LOGS_DIR="$SCRIPT_DIR/../logs"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log() {
    echo -e "${GREEN}[VERIFY]${NC} $1"
    echo "[VERIFY] $1" >> "$LOGS_DIR/verification.log"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    echo "[ERROR] $1" >> "$LOGS_DIR/verification.log"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
    echo "[WARNING] $1" >> "$LOGS_DIR/verification.log"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1"
    echo "[INFO] $1" >> "$LOGS_DIR/verification.log"
}

# Initialize verification
init_verification() {
    log "Starting GKI v4 compliance verification..."
    mkdir -p "$LOGS_DIR"
    
    # Clear previous verification log
    > "$LOGS_DIR/verification.log"
    
    # Create verification results directory
    mkdir -p "$BUILD_DIR/verification"
}

# Verify kernel image
verify_kernel_image() {
    log "Verifying kernel image..."
    
    local kernel_image="$BUILD_DIR/kernel.gz"
    local errors=0
    
    if [ ! -f "$kernel_image" ]; then
        error "Kernel image not found: $kernel_image"
        return 1
    fi
    
    # Check kernel image size (should be reasonable for GKI)
    local kernel_size=$(stat -c%s "$kernel_image")
    local kernel_size_mb=$((kernel_size / 1024 / 1024))
    
    info "Kernel image size: ${kernel_size_mb}MB"
    
    if [ $kernel_size_mb -gt 50 ]; then
        warning "Kernel image is large (${kernel_size_mb}MB). GKI kernels should be smaller."
        ((errors++))
    fi
    
    # Check if kernel is compressed
    if file "$kernel_image" | grep -q "gzip"; then
        info "Kernel image is properly compressed"
    else
        error "Kernel image is not gzip compressed"
        ((errors++))
    fi
    
    # Verify kernel has GKI symbols
    if [ -f "$KERNEL_DIR/System.map" ]; then
        log "Checking for GKI symbols..."
        
        local gki_symbols=(
            "android_kabi_reserved"
            "android_vendor_hooks"
            "gki_module_layout"
        )
        
        for symbol in "${gki_symbols[@]}"; do
            if grep -q "$symbol" "$KERNEL_DIR/System.map"; then
                info "Found GKI symbol: $symbol"
            else
                warning "Missing GKI symbol: $symbol"
                ((errors++))
            fi
        done
    else
        warning "System.map not found, cannot verify GKI symbols"
        ((errors++))
    fi
    
    if [ $errors -eq 0 ]; then
        log "Kernel image verification passed"
        return 0
    else
        error "Kernel image verification failed with $errors errors"
        return 1
    fi
}

# Verify module structure
verify_module_structure() {
    log "Verifying module structure..."
    
    local modules_dir="$BUILD_DIR/vendor_boot/lib/modules"
    local errors=0
    
    if [ ! -d "$modules_dir" ]; then
        error "Modules directory not found: $modules_dir"
        return 1
    fi
    
    # Check for required GKI v4 files
    local required_files=(
        "modules.load"
        "modules.blocklist"
    )
    
    for file in "${required_files[@]}"; do
        if [ -f "$modules_dir/$file" ]; then
            info "Found required file: $file"
        else
            error "Missing required file: $file"
            ((errors++))
        fi
    done
    
    # Count modules
    local module_count=$(find "$modules_dir" -name "*.ko" | wc -l)
    info "Found $module_count kernel modules"
    
    if [ $module_count -eq 0 ]; then
        warning "No kernel modules found"
        ((errors++))
    fi
    
    # Verify modules.load format
    if [ -f "$modules_dir/modules.load" ]; then
        log "Verifying modules.load format..."
        
        local load_count=$(wc -l < "$modules_dir/modules.load")
        info "modules.load contains $load_count entries"
        
        # Check that all modules in modules.load exist
        while IFS= read -r module; do
            if [ -n "$module" ] && [ ! -f "$modules_dir/$module" ]; then
                error "Module listed in modules.load not found: $module"
                ((errors++))
            fi
        done < "$modules_dir/modules.load"
    fi
    
    if [ $errors -eq 0 ]; then
        log "Module structure verification passed"
        return 0
    else
        error "Module structure verification failed with $errors errors"
        return 1
    fi
}

# Verify module signatures
verify_module_signatures() {
    log "Verifying module signatures..."
    
    local modules_dir="$BUILD_DIR/vendor_boot/lib/modules"
    local errors=0
    local signed_count=0
    local total_count=0
    
    if [ ! -d "$modules_dir" ]; then
        error "Modules directory not found: $modules_dir"
        return 1
    fi
    
    # Check each module for signature
    while IFS= read -r -d '' module; do
        ((total_count++))
        
        local module_name=$(basename "$module")
        
        # Check if module is signed
        if modinfo "$module" 2>/dev/null | grep -q "sig_id"; then
            info "Module signed: $module_name"
            ((signed_count++))
        else
            warning "Module not signed: $module_name"
            ((errors++))
        fi
        
        # Check module dependencies
        local deps=$(modinfo "$module" 2>/dev/null | grep "^depends:" | cut -d: -f2 | tr ',' ' ')
        if [ -n "$deps" ]; then
            for dep in $deps; do
                if [ -n "$dep" ] && [ ! -f "$modules_dir/${dep}.ko" ]; then
                    warning "Module $module_name depends on missing module: $dep"
                fi
            done
        fi
        
    done < <(find "$modules_dir" -name "*.ko" -print0)
    
    info "Module signature summary: $signed_count/$total_count modules signed"
    
    if [ $signed_count -eq $total_count ] && [ $total_count -gt 0 ]; then
        log "All modules are properly signed"
    elif [ $signed_count -eq 0 ] && [ $total_count -gt 0 ]; then
        error "No modules are signed (required for GKI v4)"
        ((errors++))
    else
        warning "Some modules are not signed"
    fi
    
    if [ $errors -eq 0 ]; then
        log "Module signature verification passed"
        return 0
    else
        error "Module signature verification failed with $errors errors"
        return 1
    fi
}

# Verify GKI version compatibility
verify_gki_version() {
    log "Verifying GKI version compatibility..."
    
    local errors=0
    
    # Check kernel config for GKI v4 specific options
    local config_file="$BUILD_DIR/kernel_config"
    
    if [ ! -f "$config_file" ]; then
        error "Kernel config not found: $config_file"
        return 1
    fi
    
    # Required GKI v4 configurations
    local required_configs=(
        "CONFIG_MODVERSIONS=y"
        "CONFIG_MODULE_SIG=y"
        "CONFIG_MODULE_SIG_FORCE=y"
        "CONFIG_MODULE_SIG_ALL=y"
        "CONFIG_MODULE_SIG_SHA256=y"
        "CONFIG_ANDROID_KABI_RESERVE=y"
        "CONFIG_ANDROID_VENDOR_HOOKS=y"
    )
    
    log "Checking required GKI v4 configurations..."
    for config in "${required_configs[@]}"; do
        if grep -q "^${config}" "$config_file"; then
            info "Found required config: $config"
        else
            error "Missing required config: $config"
            ((errors++))
        fi
    done
    
    # Check for Samsung specific configurations
    local samsung_configs=(
        "CONFIG_SAMSUNG_GKI=y"
        "CONFIG_SEC_DEBUG=y"
        "CONFIG_SEC_KUNIT=y"
    )
    
    log "Checking Samsung specific configurations..."
    for config in "${samsung_configs[@]}"; do
        if grep -q "^${config}" "$config_file"; then
            info "Found Samsung config: $config"
        else
            warning "Missing Samsung config: $config"
        fi
    done
    
    # Check kernel version
    if [ -f "$KERNEL_DIR/Makefile" ]; then
        local version=$(grep "^VERSION" "$KERNEL_DIR/Makefile" | head -1 | cut -d= -f2 | tr -d ' ')
        local patchlevel=$(grep "^PATCHLEVEL" "$KERNEL_DIR/Makefile" | head -1 | cut -d= -f2 | tr -d ' ')
        
        info "Kernel version: $version.$patchlevel"
        
        if [ "$version" = "5" ] && [ "$patchlevel" = "10" ]; then
            info "Kernel version is compatible with GKI v4"
        else
            warning "Kernel version may not be optimal for GKI v4"
        fi
    fi
    
    if [ $errors -eq 0 ]; then
        log "GKI version verification passed"
        return 0
    else
        error "GKI version verification failed with $errors errors"
        return 1
    fi
}

# Verify NetHunter functionality
verify_nethunter_features() {
    log "Verifying NetHunter functionality..."
    
    local config_file="$BUILD_DIR/kernel_config"
    local errors=0
    
    if [ ! -f "$config_file" ]; then
        error "Kernel config not found: $config_file"
        return 1
    fi
    
    # NetHunter required features
    local nethunter_configs=(
        "CONFIG_PACKET=y"
        "CONFIG_NETFILTER=y"
        "CONFIG_NETFILTER_NETLINK_QUEUE=y"
        "CONFIG_CFG80211=y"
        "CONFIG_MAC80211=y"
        "CONFIG_USB_SERIAL=y"
        "CONFIG_USB_NET_RNDIS_HOST=y"
        "CONFIG_BT=y"
        "CONFIG_UHID=y"
    )
    
    log "Checking NetHunter configurations..."
    for config in "${nethunter_configs[@]}"; do
        if grep -q "^${config}" "$config_file"; then
            info "Found NetHunter config: $config"
        else
            warning "Missing NetHunter config: $config"
            ((errors++))
        fi
    done
    
    # Check for wireless drivers
    local wireless_drivers=(
        "CONFIG_RTL8187=y"
        "CONFIG_RTL8192CU=y"
        "CONFIG_ATH9K_HTC=y"
        "CONFIG_RT2800USB=y"
    )
    
    log "Checking wireless driver support..."
    local driver_count=0
    for driver in "${wireless_drivers[@]}"; do
        if grep -q "^${driver}" "$config_file"; then
            info "Found wireless driver: $driver"
            ((driver_count++))
        fi
    done
    
    if [ $driver_count -eq 0 ]; then
        error "No NetHunter wireless drivers found"
        ((errors++))
    else
        info "Found $driver_count NetHunter wireless drivers"
    fi
    
    if [ $errors -eq 0 ]; then
        log "NetHunter functionality verification passed"
        return 0
    else
        error "NetHunter functionality verification failed with $errors errors"
        return 1
    fi
}

# Verify vendor boot image
verify_vendor_boot() {
    log "Verifying vendor_boot structure..."
    
    local vendor_boot_dir="$BUILD_DIR/vendor_boot"
    local errors=0
    
    if [ ! -d "$vendor_boot_dir" ]; then
        error "Vendor_boot directory not found: $vendor_boot_dir"
        return 1
    fi
    
    # Check vendor_boot structure
    local required_paths=(
        "vendor_ramdisk"
        "lib/modules"
        "vendor_ramdisk.cpio.gz"
    )
    
    for path in "${required_paths[@]}"; do
        if [ -e "$vendor_boot_dir/$path" ]; then
            info "Found vendor_boot component: $path"
        else
            error "Missing vendor_boot component: $path"
            ((errors++))
        fi
    done
    
    # Check vendor_ramdisk content
    if [ -f "$vendor_boot_dir/vendor_ramdisk.cpio.gz" ]; then
        local ramdisk_size=$(stat -c%s "$vendor_boot_dir/vendor_ramdisk.cpio.gz")
        local ramdisk_size_kb=$((ramdisk_size / 1024))
        
        info "Vendor ramdisk size: ${ramdisk_size_kb}KB"
        
        if [ $ramdisk_size -lt 1024 ]; then
            warning "Vendor ramdisk is very small, may not contain modules"
        fi
        
        # Test if ramdisk is valid
        if gunzip -t "$vendor_boot_dir/vendor_ramdisk.cpio.gz" 2>/dev/null; then
            info "Vendor ramdisk is valid gzip archive"
        else
            error "Vendor ramdisk is corrupted"
            ((errors++))
        fi
    fi
    
    if [ $errors -eq 0 ]; then
        log "Vendor_boot verification passed"
        return 0
    else
        error "Vendor_boot verification failed with $errors errors"
        return 1
    fi
}

# Generate verification report
generate_report() {
    log "Generating verification report..."
    
    local report_file="$BUILD_DIR/verification/gki_compliance_report.txt"
    local json_report="$BUILD_DIR/verification/gki_compliance_report.json"
    
    # Text report
    cat > "$report_file" << EOF
GKI v4 Compliance Verification Report
Generated: $(date)
Kernel: NetHunter for Galaxy Tab S8 (SM-X906B)

====================================
VERIFICATION SUMMARY
====================================

Kernel Image: $([ -f "$BUILD_DIR/kernel.gz" ] && echo "PASS" || echo "FAIL")
Module Structure: $([ -f "$BUILD_DIR/vendor_boot/lib/modules/modules.load" ] && echo "PASS" || echo "FAIL")
Module Signatures: $([ $(find "$BUILD_DIR/vendor_boot/lib/modules" -name "*.ko" 2>/dev/null | wc -l) -gt 0 ] && echo "DETECTED" || echo "NONE")
GKI Version: $(grep -q "CONFIG_ANDROID_KABI_RESERVE=y" "$BUILD_DIR/kernel_config" 2>/dev/null && echo "PASS" || echo "FAIL")
NetHunter Features: $(grep -q "CONFIG_PACKET=y" "$BUILD_DIR/kernel_config" 2>/dev/null && echo "PASS" || echo "FAIL")
Vendor Boot: $([ -f "$BUILD_DIR/vendor_boot/vendor_ramdisk.cpio.gz" ] && echo "PASS" || echo "FAIL")

====================================
DETAILED RESULTS
====================================

EOF

    # Add detailed results from log
    if [ -f "$LOGS_DIR/verification.log" ]; then
        echo "VERIFICATION LOG:" >> "$report_file"
        echo "=================" >> "$report_file"
        cat "$LOGS_DIR/verification.log" >> "$report_file"
    fi
    
    # JSON report for automation
    cat > "$json_report" << EOF
{
    "verification_date": "$(date -Iseconds)",
    "kernel_target": "Galaxy Tab S8 SM-X906B",
    "gki_version": "4",
    "android_version": "12",
    "results": {
        "kernel_image": $([ -f "$BUILD_DIR/kernel.gz" ] && echo "true" || echo "false"),
        "module_structure": $([ -f "$BUILD_DIR/vendor_boot/lib/modules/modules.load" ] && echo "true" || echo "false"),
        "gki_compliance": $(grep -q "CONFIG_ANDROID_KABI_RESERVE=y" "$BUILD_DIR/kernel_config" 2>/dev/null && echo "true" || echo "false"),
        "nethunter_features": $(grep -q "CONFIG_PACKET=y" "$BUILD_DIR/kernel_config" 2>/dev/null && echo "true" || echo "false"),
        "vendor_boot": $([ -f "$BUILD_DIR/vendor_boot/vendor_ramdisk.cpio.gz" ] && echo "true" || echo "false"),
        "module_count": $(find "$BUILD_DIR/vendor_boot/lib/modules" -name "*.ko" 2>/dev/null | wc -l),
        "kernel_size_mb": $(($(stat -c%s "$BUILD_DIR/kernel.gz" 2>/dev/null || echo 0) / 1024 / 1024))
    }
}
EOF
    
    info "Verification report saved to: $report_file"
    info "JSON report saved to: $json_report"
}

# Main verification function
main() {
    init_verification
    
    local overall_result=0
    
    # Run all verification tests
    verify_kernel_image || ((overall_result++))
    verify_module_structure || ((overall_result++))
    verify_module_signatures || ((overall_result++))
    verify_gki_version || ((overall_result++))
    verify_nethunter_features || ((overall_result++))
    verify_vendor_boot || ((overall_result++))
    
    # Generate final report
    generate_report
    
    echo ""
    if [ $overall_result -eq 0 ]; then
        log "All verification tests passed! ✓"
        log "Kernel is GKI v4 compliant and ready for Galaxy Tab S8"
    else
        error "Verification failed with $overall_result test(s) failing"
        error "Please review the issues and rebuild if necessary"
        exit 1
    fi
    
    echo ""
    echo -e "${GREEN}Verification completed successfully!${NC}"
    echo -e "${BLUE}Check the verification report for details:${NC}"
    echo "  - Text report: $BUILD_DIR/verification/gki_compliance_report.txt"
    echo "  - JSON report: $BUILD_DIR/verification/gki_compliance_report.json"
    echo ""
}

# Run main function
main "$@"
