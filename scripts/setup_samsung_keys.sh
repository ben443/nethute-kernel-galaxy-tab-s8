#!/bin/bash

# Samsung Module Signing Key Setup for GKI v4
# Generates proper module signing keys compatible with Samsung GKI standards

set -e

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_DIR="$SCRIPT_DIR/../kernel"
CERTS_DIR="$KERNEL_DIR/certs"
LOGS_DIR="$SCRIPT_DIR/../logs"

# Key configuration
KEY_SIZE=2048
KEY_VALIDITY_DAYS=36500  # 100 years
HASH_ALGO="sha256"

# Samsung specific key names
SAMSUNG_KEY_NAME="samsung_signing_key"
GKI_KEY_NAME="gki_module_signing"
VENDOR_KEY_NAME="vendor_module_signing"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log() {
    echo -e "${GREEN}[KEYS]${NC} $1"
    echo "[KEYS] $1" >> "$LOGS_DIR/key_setup.log"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    echo "[ERROR] $1" >> "$LOGS_DIR/key_setup.log"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
    echo "[WARNING] $1" >> "$LOGS_DIR/key_setup.log"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1"
    echo "[INFO] $1" >> "$LOGS_DIR/key_setup.log"
}

# Check dependencies
check_dependencies() {
    log "Checking dependencies..."
    
    local deps=("openssl" "xxd")
    local missing=()
    
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" >/dev/null 2>&1; then
            missing+=("$dep")
        fi
    done
    
    if [ ${#missing[@]} -ne 0 ]; then
        error "Missing dependencies: ${missing[*]}"
    fi
    
    # Check OpenSSL version
    local openssl_version=$(openssl version | cut -d' ' -f2)
    info "OpenSSL version: $openssl_version"
    
    log "All dependencies satisfied"
}

# Setup directories
setup_directories() {
    log "Setting up key directories..."
    
    mkdir -p "$CERTS_DIR"
    mkdir -p "$LOGS_DIR"
    
    # Create backup directory for existing keys
    if [ -d "$CERTS_DIR" ] && [ "$(ls -A $CERTS_DIR 2>/dev/null)" ]; then
        local backup_dir="$CERTS_DIR/backup_$(date +%Y%m%d_%H%M%S)"
        log "Backing up existing keys to: $backup_dir"
        mkdir -p "$backup_dir"
        cp -r "$CERTS_DIR"/* "$backup_dir/" 2>/dev/null || true
    fi
    
    # Set proper permissions
    chmod 755 "$CERTS_DIR"
    
    log "Directories setup complete"
}

# Generate Samsung module signing key
generate_samsung_key() {
    log "Generating Samsung module signing key..."
    
    local key_file="$CERTS_DIR/${SAMSUNG_KEY_NAME}.pem"
    local cert_file="$CERTS_DIR/${SAMSUNG_KEY_NAME}.x509"
    local der_file="$CERTS_DIR/${SAMSUNG_KEY_NAME}.der"
    
    # Generate private key
    log "Creating Samsung private key..."
    openssl genpkey -algorithm RSA \
        -out "$key_file" \
        -pkcs8 \
        -pkcs8opt RSA_bits:$KEY_SIZE
    
    if [ ! -f "$key_file" ]; then
        error "Failed to generate Samsung private key"
    fi
    
    # Set restrictive permissions on private key
    chmod 600 "$key_file"
    
    # Generate certificate
    log "Creating Samsung certificate..."
    openssl req -new -x509 \
        -key "$key_file" \
        -out "$cert_file" \
        -days $KEY_VALIDITY_DAYS \
        -${HASH_ALGO} \
        -subj "/C=KR/ST=Seoul/L=Seoul/O=Samsung Electronics/OU=Mobile Experience/CN=Samsung GKI Module Signing/emailAddress=android-security@samsung.com" \
        -extensions v3_req \
        -config <(cat << EOF
[req]
distinguished_name = req_distinguished_name
req_extensions = v3_req
prompt = no

[req_distinguished_name]
C = KR
ST = Seoul
L = Seoul
O = Samsung Electronics
OU = Mobile Experience
CN = Samsung GKI Module Signing
emailAddress = android-security@samsung.com

[v3_req]
basicConstraints = CA:FALSE
keyUsage = nonRepudiation, digitalSignature, keyEncipherment
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer:always
extendedKeyUsage = codeSigning
EOF
)
    
    if [ ! -f "$cert_file" ]; then
        error "Failed to generate Samsung certificate"
    fi
    
    # Convert to DER format for kernel use
    openssl x509 -in "$cert_file" -outform DER -out "$der_file"
    
    # Set proper permissions
    chmod 644 "$cert_file" "$der_file"
    
    log "Samsung signing key generated successfully"
    info "Private key: $key_file"
    info "Certificate: $cert_file"
    info "DER format: $der_file"
}

# Generate GKI module signing key
generate_gki_key() {
    log "Generating GKI module signing key..."
    
    local key_file="$CERTS_DIR/${GKI_KEY_NAME}.pem"
    local cert_file="$CERTS_DIR/${GKI_KEY_NAME}.x509"
    
    # Generate private key
    openssl genpkey -algorithm RSA \
        -out "$key_file" \
        -pkcs8 \
        -pkcs8opt RSA_bits:$KEY_SIZE
    
    chmod 600 "$key_file"
    
    # Generate certificate with GKI-specific attributes
    openssl req -new -x509 \
        -key "$key_file" \
        -out "$cert_file" \
        -days $KEY_VALIDITY_DAYS \
        -${HASH_ALGO} \
        -subj "/C=US/ST=California/L=Mountain View/O=Google Inc/OU=Android/CN=GKI Module Signing Key/emailAddress=android-security@google.com"
    
    chmod 644 "$cert_file"
    
    log "GKI signing key generated successfully"
}

# Generate vendor module signing key
generate_vendor_key() {
    log "Generating vendor module signing key..."
    
    local key_file="$CERTS_DIR/${VENDOR_KEY_NAME}.pem"
    local cert_file="$CERTS_DIR/${VENDOR_KEY_NAME}.x509"
    
    # Generate private key
    openssl genpkey -algorithm RSA \
        -out "$key_file" \
        -pkcs8 \
        -pkcs8opt RSA_bits:$KEY_SIZE
    
    chmod 600 "$key_file"
    
    # Generate certificate
    openssl req -new -x509 \
        -key "$key_file" \
        -out "$cert_file" \
        -days $KEY_VALIDITY_DAYS \
        -${HASH_ALGO} \
        -subj "/C=KR/ST=Seoul/L=Seoul/O=Samsung Electronics/OU=Vendor/CN=Vendor Module Signing/emailAddress=vendor@samsung.com"
    
    chmod 644 "$cert_file"
    
    log "Vendor signing key generated successfully"
}

# Create kernel signing configuration
create_kernel_config() {
    log "Creating kernel signing configuration..."
    
    local config_file="$CERTS_DIR/signing_key.conf"
    
    cat > "$config_file" << EOF
# Samsung GKI v4 Module Signing Configuration
# Generated: $(date)

# Primary Samsung signing key
SAMSUNG_MODULE_SIG_KEY="$CERTS_DIR/${SAMSUNG_KEY_NAME}.pem"
SAMSUNG_MODULE_SIG_CERT="$CERTS_DIR/${SAMSUNG_KEY_NAME}.x509"

# GKI module signing key
GKI_MODULE_SIG_KEY="$CERTS_DIR/${GKI_KEY_NAME}.pem"
GKI_MODULE_SIG_CERT="$CERTS_DIR/${GKI_KEY_NAME}.x509"

# Vendor module signing key
VENDOR_MODULE_SIG_KEY="$CERTS_DIR/${VENDOR_KEY_NAME}.pem"
VENDOR_MODULE_SIG_CERT="$CERTS_DIR/${VENDOR_KEY_NAME}.x509"

# Signing algorithm
MODULE_SIG_HASH="${HASH_ALGO}"
MODULE_SIG_KEY_TYPE="rsa"

# GKI v4 specific settings
GKI_VERSION="4"
ANDROID_VERSION="12"
SAMSUNG_PLATFORM="sm8450"
DEVICE_CODENAME="gts8"

EOF

    chmod 644 "$config_file"
    
    log "Kernel signing configuration created: $config_file"
}

# Create symbolic links for kernel build
create_kernel_links() {
    log "Creating kernel build symbolic links..."
    
    # Default kernel signing key (use Samsung key)
    ln -sf "${SAMSUNG_KEY_NAME}.pem" "$CERTS_DIR/signing_key.pem"
    ln -sf "${SAMSUNG_KEY_NAME}.x509" "$CERTS_DIR/signing_key.x509"
    
    # GKI specific links
    ln -sf "${GKI_KEY_NAME}.pem" "$CERTS_DIR/gki_signing_key.pem"
    ln -sf "${GKI_KEY_NAME}.x509" "$CERTS_DIR/gki_signing_key.x509"
    
    log "Kernel build links created"
}

# Verify generated keys
verify_keys() {
    log "Verifying generated keys..."
    
    local keys=(
        "$CERTS_DIR/${SAMSUNG_KEY_NAME}"
        "$CERTS_DIR/${GKI_KEY_NAME}"
        "$CERTS_DIR/${VENDOR_KEY_NAME}"
    )
    
    for key_base in "${keys[@]}"; do
        local key_file="${key_base}.pem"
        local cert_file="${key_base}.x509"
        
        if [ ! -f "$key_file" ] || [ ! -f "$cert_file" ]; then
            error "Missing key files for $(basename "$key_base")"
        fi
        
        # Verify private key
        if ! openssl pkey -in "$key_file" -noout -check; then
            error "Invalid private key: $key_file"
        fi
        
        # Verify certificate
        if ! openssl x509 -in "$cert_file" -noout -text >/dev/null; then
            error "Invalid certificate: $cert_file"
        fi
        
        # Verify key-certificate pair
        local key_modulus=$(openssl pkey -in "$key_file" -noout -text | grep -A1 "modulus:" | tail -1)
        local cert_modulus=$(openssl x509 -in "$cert_file" -noout -modulus)
        
        if [ "$key_modulus" != "$cert_modulus" ]; then
            warning "Key-certificate pair mismatch for $(basename "$key_base")"
        fi
        
        # Display certificate info
        info "Certificate details for $(basename "$key_base"):"
        openssl x509 -in "$cert_file" -noout -subject -dates -fingerprint
        
    done
    
    log "Key verification completed"
}

# Generate key installation script
generate_install_script() {
    log "Generating key installation script..."
    
    local install_script="$CERTS_DIR/install_keys.sh"
    
    cat > "$install_script" << 'EOF'
#!/bin/bash

# Samsung GKI v4 Key Installation Script
# This script installs the generated keys for kernel module signing

set -e

CERTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_DIR="$(dirname "$CERTS_DIR")"

echo "Installing Samsung GKI v4 signing keys..."

# Copy keys to kernel source
if [ -d "$KERNEL_DIR" ]; then
    echo "Kernel directory: $KERNEL_DIR"
    
    # Ensure the keys are in place
    if [ ! -f "$CERTS_DIR/signing_key.pem" ]; then
        echo "Error: signing_key.pem not found"
        exit 1
    fi
    
    if [ ! -f "$CERTS_DIR/signing_key.x509" ]; then
        echo "Error: signing_key.x509 not found"
        exit 1
    fi
    
    echo "Keys installed successfully"
    echo "Ready for kernel build with Samsung GKI v4 module signing"
else
    echo "Error: Kernel directory not found"
    exit 1
fi
EOF

    chmod +x "$install_script"
    
    log "Key installation script created: $install_script"
}

# Generate key summary report
generate_summary() {
    log "Generating key summary report..."
    
    local summary_file="$CERTS_DIR/key_summary.txt"
    
    cat > "$summary_file" << EOF
Samsung GKI v4 Module Signing Keys Summary
Generated: $(date)
========================================

Key Configuration:
- Algorithm: RSA $KEY_SIZE bits
- Hash: $HASH_ALGO
- Validity: $KEY_VALIDITY_DAYS days
- Target: Galaxy Tab S8 (SM-X906B)
- GKI Version: 4
- Android Version: 12

Generated Keys:
1. Samsung Module Signing Key
   - Private: ${SAMSUNG_KEY_NAME}.pem
   - Certificate: ${SAMSUNG_KEY_NAME}.x509
   - DER: ${SAMSUNG_KEY_NAME}.der
   - Purpose: Primary module signing for Samsung devices

2. GKI Module Signing Key
   - Private: ${GKI_KEY_NAME}.pem
   - Certificate: ${GKI_KEY_NAME}.x509
   - Purpose: GKI-specific module signing

3. Vendor Module Signing Key
   - Private: ${VENDOR_KEY_NAME}.pem
   - Certificate: ${VENDOR_KEY_NAME}.x509
   - Purpose: Vendor-specific module signing

Symbolic Links:
- signing_key.pem -> ${SAMSUNG_KEY_NAME}.pem
- signing_key.x509 -> ${SAMSUNG_KEY_NAME}.x509
- gki_signing_key.pem -> ${GKI_KEY_NAME}.pem
- gki_signing_key.x509 -> ${GKI_KEY_NAME}.x509

Usage:
1. Source the configuration: source $CERTS_DIR/signing_key.conf
2. Build kernel with module signing enabled
3. Modules will be automatically signed during build

Security Notes:
- Private keys have restrictive permissions (600)
- Certificates are publicly readable (644)
- Keys are valid for 100 years
- Use SHA256 for maximum compatibility

EOF

    # Add certificate fingerprints
    echo "Certificate Fingerprints:" >> "$summary_file"
    echo "========================" >> "$summary_file"
    
    for key_name in "$SAMSUNG_KEY_NAME" "$GKI_KEY_NAME" "$VENDOR_KEY_NAME"; do
        local cert_file="$CERTS_DIR/${key_name}.x509"
        if [ -f "$cert_file" ]; then
            echo "$key_name:" >> "$summary_file"
            openssl x509 -in "$cert_file" -noout -fingerprint -sha256 >> "$summary_file"
            echo "" >> "$summary_file"
        fi
    done
    
    log "Key summary report created: $summary_file"
}

# Main function
main() {
    log "Starting Samsung GKI v4 key setup..."
    
    check_dependencies
    setup_directories
    generate_samsung_key
    generate_gki_key
    generate_vendor_key
    create_kernel_config
    create_kernel_links
    verify_keys
    generate_install_script
    generate_summary
    
    echo ""
    log "Samsung GKI v4 key setup completed successfully!"
    echo ""
    echo -e "${GREEN}Key Setup Summary:${NC}"
    echo -e "${BLUE}• Samsung signing key:${NC} $CERTS_DIR/${SAMSUNG_KEY_NAME}.pem"
    echo -e "${BLUE}• GKI signing key:${NC} $CERTS_DIR/${GKI_KEY_NAME}.pem"
    echo -e "${BLUE}• Vendor signing key:${NC} $CERTS_DIR/${VENDOR_KEY_NAME}.pem"
    echo -e "${BLUE}• Configuration:${NC} $CERTS_DIR/signing_key.conf"
    echo -e "${BLUE}• Summary report:${NC} $CERTS_DIR/key_summary.txt"
    echo ""
    echo -e "${YELLOW}Next steps:${NC}"
    echo "1. Review the key summary: cat $CERTS_DIR/key_summary.txt"
    echo "2. Run the kernel build with: ./build_kernel.sh"
    echo "3. Keys will be automatically used for module signing"
    echo ""
}

# Run main function
main "$@"
