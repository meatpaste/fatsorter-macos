#!/bin/bash

# =============================================================================
# FAT Drive Sorter for macOS
# A wrapper around fatsort with progress indication and user-friendly interface
# =============================================================================

set -e

# Colors for terminal output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Spinner characters
SPINNER='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'

# -----------------------------------------------------------------------------
# Helper Functions
# -----------------------------------------------------------------------------

print_header() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}       ${BOLD}FAT Drive Sorter${NC} - Sort files on FAT drives           ${CYAN}║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

print_step() {
    echo -e "${BLUE}▶${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

spinner_start() {
    local msg="$1"
    local i=0
    while true; do
        printf "\r${BLUE}${SPINNER:$i:1}${NC} %s" "$msg"
        i=$(( (i + 1) % ${#SPINNER} ))
        sleep 0.1
    done &
    SPINNER_PID=$!
}

spinner_stop() {
    if [ -n "$SPINNER_PID" ]; then
        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true
        printf "\r"
    fi
}

cleanup() {
    spinner_stop
    # Re-mount the drive if we unmounted it
    if [ -n "$DEVICE_TO_REMOUNT" ] && [ -n "$MOUNT_POINT" ]; then
        echo ""
        print_step "Re-mounting drive..."
        diskutil mount "$DEVICE_TO_REMOUNT" >/dev/null 2>&1 || true
    fi
}

trap cleanup EXIT

# -----------------------------------------------------------------------------
# Check Dependencies
# -----------------------------------------------------------------------------

check_fatsort() {
    if command -v fatsort &>/dev/null; then
        FATSORT_CMD="fatsort"
        return 0
    fi
    
    # Check if installed via Homebrew
    if [ -f "/opt/homebrew/bin/fatsort" ]; then
        FATSORT_CMD="/opt/homebrew/bin/fatsort"
        return 0
    fi
    
    if [ -f "/usr/local/bin/fatsort" ]; then
        FATSORT_CMD="/usr/local/bin/fatsort"
        return 0
    fi
    
    # Check inside FatDriveSorter.app bundle
    if [ -f "/Applications/FatDriveSorter.app/Contents/MacOS/fatsort" ]; then
        FATSORT_CMD="/Applications/FatDriveSorter.app/Contents/MacOS/fatsort"
        return 0
    fi
    
    return 1
}

install_fatsort() {
    print_step "fatsort not found. Attempting to install via Homebrew..."
    
    if ! command -v brew &>/dev/null; then
        print_error "Homebrew is not installed."
        echo ""
        echo "Please install Homebrew first:"
        echo -e "  ${CYAN}/bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"${NC}"
        echo ""
        echo "Or install fatsort manually from: https://fatsort.sourceforge.io/"
        exit 1
    fi
    
    spinner_start "Installing fatsort..."
    if brew install fatsort >/dev/null 2>&1; then
        spinner_stop
        print_success "fatsort installed successfully"
        FATSORT_CMD="fatsort"
    else
        spinner_stop
        print_error "Failed to install fatsort"
        exit 1
    fi
}

# -----------------------------------------------------------------------------
# Drive Detection and Selection
# -----------------------------------------------------------------------------

list_fat_drives() {
    echo ""
    print_step "Scanning for FAT drives..."
    echo ""
    
    # Get list of FAT volumes
    FAT_DRIVES=()
    
    while IFS= read -r line; do
        if [ -n "$line" ]; then
            # Parse diskutil output
            DEVICE=$(echo "$line" | awk '{print $1}')
            
            # Get more info about this device
            INFO=$(diskutil info "$DEVICE" 2>/dev/null)
            
            # Check if it's a FAT filesystem
            FS_TYPE=$(echo "$INFO" | grep "Type (Bundle):" | awk -F': +' '{print $2}')
            FS_NAME=$(echo "$INFO" | grep "File System Personality:" | awk -F': +' '{print $2}')
            VOL_NAME=$(echo "$INFO" | grep "Volume Name:" | awk -F': +' '{print $2}')
            MOUNT_PT=$(echo "$INFO" | grep "Mount Point:" | awk -F': +' '{print $2}')
            TOTAL_SIZE=$(echo "$INFO" | grep "Disk Size:" | awk -F': +' '{print $2}' | awk '{print $1, $2}')
            
            # Check for FAT or exFAT
            if [[ "$FS_TYPE" == *"FAT"* ]] || [[ "$FS_NAME" == *"FAT"* ]] || [[ "$FS_TYPE" == *"exfat"* ]] || [[ "$FS_NAME" == *"exFAT"* ]]; then
                FAT_DRIVES+=("$DEVICE|$VOL_NAME|$FS_NAME|$TOTAL_SIZE|$MOUNT_PT")
            fi
        fi
    done < <(diskutil list | grep -E "^\s+[0-9]+:" | grep -v "Container" | awk '{print $NF}' | while read dev; do echo "/dev/$dev"; done)
    
    if [ ${#FAT_DRIVES[@]} -eq 0 ]; then
        print_warning "No FAT drives found."
        echo ""
        echo "Make sure your FAT/exFAT drive is connected and try again."
        exit 1
    fi
    
    echo -e "${BOLD}Found ${#FAT_DRIVES[@]} FAT drive(s):${NC}"
    echo ""
    printf "  ${BOLD}%-4s %-15s %-20s %-12s %-10s${NC}\n" "#" "Device" "Volume Name" "Type" "Size"
    echo "  ─────────────────────────────────────────────────────────────────"
    
    i=1
    for drive in "${FAT_DRIVES[@]}"; do
        IFS='|' read -r dev vol fs size mount <<< "$drive"
        [ -z "$vol" ] && vol="(unnamed)"
        printf "  %-4s %-15s %-20s %-12s %-10s\n" "$i)" "$dev" "$vol" "$fs" "$size"
        ((i++))
    done
    echo ""
}

select_drive() {
    while true; do
        read -p "Select drive number (1-${#FAT_DRIVES[@]}) or 'q' to quit: " choice
        
        if [[ "$choice" == "q" ]] || [[ "$choice" == "Q" ]]; then
            echo "Cancelled."
            exit 0
        fi
        
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le ${#FAT_DRIVES[@]} ]; then
            SELECTED_INDEX=$((choice - 1))
            IFS='|' read -r SELECTED_DEVICE SELECTED_VOL SELECTED_FS SELECTED_SIZE MOUNT_POINT <<< "${FAT_DRIVES[$SELECTED_INDEX]}"
            break
        else
            print_error "Invalid selection. Please enter a number between 1 and ${#FAT_DRIVES[@]}"
        fi
    done
}

# -----------------------------------------------------------------------------
# Sort Options
# -----------------------------------------------------------------------------

select_sort_options() {
    echo ""
    echo -e "${BOLD}Sort Options:${NC}"
    echo ""
    echo "  1) Alphabetical (A-Z, case-insensitive) - Default"
    echo "  2) Natural order (file1, file2, file10 instead of file1, file10, file2)"
    echo "  3) By modification date (newest first)"
    echo "  4) By modification date (oldest first)"
    echo ""
    
    read -p "Select sort order (1-4) [1]: " sort_choice
    sort_choice=${sort_choice:-1}
    
    case "$sort_choice" in
        1) SORT_OPTS="-c" ;;
        2) SORT_OPTS="-n -c" ;;
        3) SORT_OPTS="-t -r" ;;
        4) SORT_OPTS="-t" ;;
        *) SORT_OPTS="-c" ;;
    esac
    
    echo ""
    echo -e "${BOLD}Directory handling:${NC}"
    echo ""
    echo "  1) Directories first (default)"
    echo "  2) Files first"
    echo "  3) Mixed (no differentiation)"
    echo ""
    
    read -p "Select directory handling (1-3) [1]: " dir_choice
    dir_choice=${dir_choice:-1}
    
    case "$dir_choice" in
        1) SORT_OPTS="$SORT_OPTS -o d" ;;
        2) SORT_OPTS="$SORT_OPTS -o f" ;;
        3) SORT_OPTS="$SORT_OPTS -o a" ;;
        *) SORT_OPTS="$SORT_OPTS -o d" ;;
    esac
    
    echo ""
    read -p "Sort specific directory only? (leave empty for entire drive): " specific_dir
    
    if [ -n "$specific_dir" ]; then
        SORT_OPTS="$SORT_OPTS -D \"$specific_dir\""
    fi
}

# -----------------------------------------------------------------------------
# Progress Tracking
# -----------------------------------------------------------------------------

count_items() {
    local mount_point="$1"
    if [ -d "$mount_point" ]; then
        find "$mount_point" -type f 2>/dev/null | wc -l | tr -d ' '
    else
        echo "0"
    fi
}

# -----------------------------------------------------------------------------
# Main Sorting Function
# -----------------------------------------------------------------------------

perform_sort() {
    echo ""
    echo -e "${BOLD}Summary:${NC}"
    echo "  Device:    $SELECTED_DEVICE"
    echo "  Volume:    $SELECTED_VOL"
    echo "  Type:      $SELECTED_FS"
    echo "  Size:      $SELECTED_SIZE"
    echo ""
    
    # Count files before sorting
    if [ -n "$MOUNT_POINT" ] && [ -d "$MOUNT_POINT" ]; then
        FILE_COUNT=$(count_items "$MOUNT_POINT")
        print_step "Found approximately $FILE_COUNT files to process"
    fi
    
    echo ""
    print_warning "The drive must be unmounted during sorting."
    print_warning "Make sure no files are open from this drive!"
    echo ""
    
    read -p "Proceed with sorting? (y/N): " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        echo "Cancelled."
        exit 0
    fi
    
    echo ""
    
    # Unmount the drive
    if [ -n "$MOUNT_POINT" ]; then
        print_step "Unmounting $SELECTED_DEVICE..."
        DEVICE_TO_REMOUNT="$SELECTED_DEVICE"
        
        if ! diskutil unmount "$SELECTED_DEVICE" >/dev/null 2>&1; then
            print_error "Failed to unmount drive. Make sure no files are in use."
            exit 1
        fi
        print_success "Drive unmounted"
    fi
    
    # Get the raw device (without slice number for fatsort)
    RAW_DEVICE="$SELECTED_DEVICE"
    
    echo ""
    print_step "Sorting files on $RAW_DEVICE..."
    echo ""
    
    # Progress bar setup
    START_TIME=$(date +%s)
    
    # Run fatsort with progress output
    echo -e "${CYAN}────────────────────────────────────────────────────────────────${NC}"
    
    # Execute fatsort
    if eval "sudo $FATSORT_CMD $SORT_OPTS \"$RAW_DEVICE\"" 2>&1 | while IFS= read -r line; do
        # Show fatsort output with formatting
        if [[ "$line" == *"Sorting"* ]]; then
            echo -e "  ${BLUE}→${NC} $line"
        elif [[ "$line" == *"directory"* ]] || [[ "$line" == *"Directory"* ]]; then
            echo -e "  ${GREEN}✓${NC} $line"
        else
            echo "  $line"
        fi
    done; then
        echo -e "${CYAN}────────────────────────────────────────────────────────────────${NC}"
        echo ""
        
        END_TIME=$(date +%s)
        DURATION=$((END_TIME - START_TIME))
        
        print_success "Sorting complete! (${DURATION}s)"
    else
        echo -e "${CYAN}────────────────────────────────────────────────────────────────${NC}"
        print_error "Sorting failed!"
        exit 1
    fi
    
    # Remount the drive
    echo ""
    print_step "Re-mounting $SELECTED_DEVICE..."
    
    if diskutil mount "$SELECTED_DEVICE" >/dev/null 2>&1; then
        DEVICE_TO_REMOUNT=""  # Clear so cleanup doesn't try again
        NEW_MOUNT=$(diskutil info "$SELECTED_DEVICE" | grep "Mount Point:" | awk -F': +' '{print $2}')
        print_success "Drive mounted at: $NEW_MOUNT"
    else
        print_warning "Could not auto-remount. Please reconnect the drive."
    fi
    
    echo ""
    echo -e "${GREEN}${BOLD}Done!${NC} Your files are now sorted."
    echo ""
}

# -----------------------------------------------------------------------------
# Preview Mode (List current order)
# -----------------------------------------------------------------------------

preview_order() {
    echo ""
    print_step "Current file order on $SELECTED_DEVICE:"
    echo ""
    
    if [ -n "$MOUNT_POINT" ]; then
        print_step "Unmounting for raw access..."
        DEVICE_TO_REMOUNT="$SELECTED_DEVICE"
        diskutil unmount "$SELECTED_DEVICE" >/dev/null 2>&1
    fi
    
    echo -e "${CYAN}────────────────────────────────────────────────────────────────${NC}"
    sudo "$FATSORT_CMD" -l "$SELECTED_DEVICE" 2>&1 | head -50
    echo -e "${CYAN}────────────────────────────────────────────────────────────────${NC}"
    echo ""
    echo "(Showing first 50 entries)"
    
    if [ -n "$DEVICE_TO_REMOUNT" ]; then
        print_step "Re-mounting..."
        diskutil mount "$SELECTED_DEVICE" >/dev/null 2>&1
        DEVICE_TO_REMOUNT=""
    fi
}

# -----------------------------------------------------------------------------
# Main Menu
# -----------------------------------------------------------------------------

main_menu() {
    echo ""
    echo -e "${BOLD}What would you like to do?${NC}"
    echo ""
    echo "  1) Sort files on the drive"
    echo "  2) Preview current file order"
    echo "  3) Select a different drive"
    echo "  4) Quit"
    echo ""
    
    read -p "Select option (1-4): " action
    
    case "$action" in
        1)
            select_sort_options
            perform_sort
            ;;
        2)
            preview_order
            main_menu
            ;;
        3)
            list_fat_drives
            select_drive
            main_menu
            ;;
        4)
            echo "Goodbye!"
            exit 0
            ;;
        *)
            print_error "Invalid option"
            main_menu
            ;;
    esac
}

# -----------------------------------------------------------------------------
# Entry Point
# -----------------------------------------------------------------------------

main() {
    print_header
    
    # Check for root/sudo capability
    if ! sudo -v 2>/dev/null; then
        print_error "This script requires sudo privileges to access raw disk devices."
        exit 1
    fi
    
    # Check for fatsort
    if ! check_fatsort; then
        install_fatsort
    else
        print_success "Found fatsort at: $FATSORT_CMD"
    fi
    
    # List and select drive
    list_fat_drives
    select_drive
    
    # Main menu
    main_menu
}

# Run main function
main "$@"
