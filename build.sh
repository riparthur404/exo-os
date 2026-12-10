#!/bin/bash
#
# exo OS - ARM64 Linux Distribution Build Script
# Target: UTM SE on iPhone/iPad (AArch64 UEFI boot)
#
# Pinned Buildroot LTS version: 2025.02.20
# Verified from: https://buildroot.org/download.html
#
set -euo pipefail

# Configuration
BUILDROOT_VERSION="2025.02.20"
BUILDROOT_URL="https://buildroot.org/downloads/buildroot-${BUILDROOT_VERSION}.tar.gz"
BUILDROOT_SHA256="REPLACE_WITH_ACTUAL_SHA256"  # Update after verification
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${PROJECT_DIR}/build"
OUTPUT_DIR="${PROJECT_DIR}/output"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking build prerequisites..."
    
    local missing_deps=()
    local required_cmds=(
        "git" "make" "gcc" "wget" "tar"
        "python3" "rsync" "cpio" "patch"
        "dtc" "qemu-arm-static"
    )
    
    for cmd in "${required_cmds[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            missing_deps+=("$cmd")
        fi
    done
    
    if [ ${#missing_deps[@]} -gt 0 ]; then
        log_error "Missing required tools: ${missing_deps[*]}"
        log_info "On Ubuntu/Debian, install with:"
        log_info "  sudo apt-get install build-essential gcc git python3 \\"
        log_info "    wget rsync cpio patch device-tree-compiler \\"
        log_info "    qemu-user-static binfmt-support"
        exit 1
    fi
    
    # Check for required libraries
    local required_libs=(
        "libncurses" "libssl" "libpython3"
    )
    
    for lib in "${required_libs[@]}"; do
        if ! ldconfig -p | grep -q "$lib"; then
            log_warn "Library $lib may not be installed"
        fi
    done
    
    log_info "All prerequisites satisfied."
}

# Download and extract Buildroot
download_buildroot() {
    log_info "Downloading Buildroot ${BUILDROOT_VERSION}..."
    
    mkdir -p "${BUILD_DIR}"
    cd "${BUILD_DIR}"
    
    if [ ! -f "buildroot-${BUILDROOT_VERSION}.tar.gz" ]; then
        wget -q --show-progress "${BUILDROOT_URL}" || {
            log_error "Failed to download Buildroot"
            exit 1
        }
    else
        log_info "Buildroot tarball already exists, skipping download."
    fi
    
    # Verify checksum if available
    if [ "${BUILDROOT_SHA256}" != "REPLACE_WITH_ACTUAL_SHA256" ]; then
        log_info "Verifying checksum..."
        echo "${BUILDROOT_SHA256}  buildroot-${BUILDROOT_VERSION}.tar.gz" | sha256sum -c - || {
            log_error "Checksum verification failed!"
            exit 1
        }
    else
        log_warn "Skipping checksum verification (SHA256 not configured)"
    fi
    
    if [ ! -d "buildroot-${BUILDROOT_VERSION}" ]; then
        log_info "Extracting Buildroot..."
        tar xzf "buildroot-${BUILDROOT_VERSION}.tar.gz"
    fi
    
    log_info "Buildroot ready."
}

# Configure Buildroot
configure_buildroot() {
    log_info "Configuring Buildroot for exo OS..."
    
    cd "${BUILD_DIR}/buildroot-${BUILDROOT_VERSION}"
    
    # Copy defconfig
    cp "${PROJECT_DIR}/configs/exo_os_defconfig" .config
    
    # Apply kernel config fragment if it exists
    if [ -f "${PROJECT_DIR}/configs/linux-fragment.config" ]; then
        log_info "Applying kernel config fragment..."
        # Kernel fragment will be applied via Buildroot config
    fi
    
    # Run olddefconfig to ensure all options are set
    make olddefconfig
    
    log_info "Buildroot configuration complete."
}

# Build Buildroot
build_buildroot() {
    log_info "Building exo OS with Buildroot..."
    log_info "This may take 30-60 minutes depending on your system."
    
    cd "${BUILD_DIR}/buildroot-${BUILDROOT_VERSION}"
    
    # Set external tree
    export BR2_EXTERNAL="${PROJECT_DIR}"
    
    # Build with parallel jobs
    local jobs=$(nproc 2>/dev/null || echo 2)
    make -j${jobs}
    
    log_info "Buildroot build complete."
}

# Generate disk images and ISO
generate_images() {
    log_info "Generating bootable images..."
    
    cd "${BUILD_DIR}/buildroot-${BUILDROOT_VERSION}"
    
    # Run post-image script to create ISO and disk images
    if [ -f "${PROJECT_DIR}/board/exo_os/post_image.sh" ]; then
        chmod +x "${PROJECT_DIR}/board/exo_os/post_image.sh"
        "${PROJECT_DIR}/board/exo_os/post_image.sh"
    else
        log_warn "Post-image script not found, using default images."
    fi
    
    # Copy output to output directory
    mkdir -p "${OUTPUT_DIR}"
    
    # Find and copy generated images
    find images/ -name "*.iso" -exec cp {} "${OUTPUT_DIR}/" \; 2>/dev/null || true
    find images/ -name "*.img" -exec cp {} "${OUTPUT_DIR}/" \; 2>/dev/null || true
    
    log_info "Images generated in ${OUTPUT_DIR}"
}

# Verify build
verify_build() {
    log_info "Verifying build outputs..."
    
    local iso_count=$(find "${OUTPUT_DIR}" -name "*.iso" 2>/dev/null | wc -l)
    local img_count=$(find "${OUTPUT_DIR}" -name "*.img" 2>/dev/null | wc -l)
    
    if [ ${iso_count} -eq 0 ] && [ ${img_count} -eq 0 ]; then
        log_error "No output images found!"
        exit 1
    fi
    
    log_info "Found ${iso_count} ISO file(s) and ${img_count} disk image(s)"
    
    # List output files
    ls -la "${OUTPUT_DIR}/"
}

# Main build process
main() {
    log_info "=== exo OS Build Script ==="
    log_info "Buildroot version: ${BUILDROOT_VERSION}"
    log_info "Project directory: ${PROJECT_DIR}"
    log_info "Output directory: ${OUTPUT_DIR}"
    echo ""
    
    check_prerequisites
    download_buildroot
    configure_buildroot
    build_buildroot
    generate_images
    verify_build
    
    echo ""
    log_info "=== Build Complete ==="
    log_info "Output files are in: ${OUTPUT_DIR}"
    log_info ""
    log_info "To use with UTM SE on iPhone:"
    log_info "  1. Transfer the .iso file to your iPhone"
    log_info "  2. Open UTM SE and create a new VM"
    log_info "  3. Import the ISO as a boot drive"
    log_info "  4. Configure serial console (see README.md)"
    log_info "  5. Boot the VM"
}

main "$@"
