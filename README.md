# FAT Drive Sorter for macOS

Great for sorting music files into logical order on music players such as 'C5 lossless player' https://amzn.to/4qT7JzT

A user-friendly command-line wrapper around `fatsort` that helps you sort files on FAT and exFAT drives with an interactive interface and progress indication.

## What It Does

This script sorts the directory entries on FAT/exFAT formatted drives to control the order in which files appear. This is particularly useful for:

- **Car stereos and older media players** that play files in the order they appear on disk (not alphabetically)
- **Digital photo frames** that display images in disk order
- **Legacy devices** that don't support alphabetical sorting
- **Organizing USB drives** for sequential playback

## Features

- Interactive drive selection menu
- Automatic detection of FAT/exFAT drives
- Multiple sorting options (alphabetical, natural order, by date)
- Directory handling options (directories first, files first, or mixed)
- Progress indication and status updates
- Automatic drive unmounting and remounting
- Preview mode to see current file order
- Colored terminal output for better readability

## Requirements

- macOS (uses `diskutil`)
- `fatsort` utility (will auto-install via Homebrew if not present)
- Sudo privileges (required for raw disk access)

## Installation

1. Download or clone this repository
2. Make the script executable:
   ```bash
   chmod +x fatsort.sh
   ```

The script will automatically install `fatsort` via Homebrew on first run if it's not already installed.

## Usage

Run the script:

```bash
./fatsort.sh
```

Or with bash:

```bash
bash fatsort.sh
```

### Interactive Menu

The script will guide you through:

1. **Drive Selection** - Displays all connected FAT/exFAT drives
2. **Action Menu** - Choose to sort, preview, or switch drives
3. **Sort Options** - Configure sorting behavior:
   - Alphabetical (case-insensitive)
   - Natural order (file1, file2, file10)
   - By modification date (newest/oldest first)
4. **Directory Handling** - Choose whether directories appear first, last, or mixed with files
5. **Confirmation** - Review settings before sorting

### Sort Options Explained

**Sort Order:**
- **Alphabetical (A-Z)** - Standard alphabetical sorting, case-insensitive
- **Natural order** - Handles numbers naturally (file1, file2, file10 instead of file1, file10, file2)
- **By date (newest first)** - Most recently modified files first
- **By date (oldest first)** - Oldest files first

**Directory Handling:**
- **Directories first** - All folders appear before files (default)
- **Files first** - All files appear before folders
- **Mixed** - No distinction between files and folders

## Example Use Cases

### Car Stereo USB Drive

If your car stereo plays songs in disk order rather than alphabetically:

```bash
./fatsort.sh
# Select your USB drive
# Choose "Alphabetical" sort
# Choose "Files first" or "Directories first" based on preference
```

### Photo Frame

For a digital photo frame that displays images in the order they were copied:

```bash
./fatsort.sh
# Select your SD card or USB drive
# Choose "By modification date" to show newest photos first
# Choose "Files first" to avoid directory entries
```

### Organizing Music Albums

To ensure albums play in the correct order on older devices:

```bash
./fatsort.sh
# Select your drive
# Choose "Natural order" to handle track numbers correctly
# Choose "Directories first" to organize by album folders
```

## Troubleshooting

### "This script requires sudo privileges"
The script needs sudo access to work with raw disk devices. Run it from a terminal where you can enter your password.

### "Failed to unmount drive"
Make sure no files from the drive are open in Finder or other applications. Close any open files and try again.

### "No FAT drives found"
Ensure your drive is:
- Properly connected
- Formatted as FAT, FAT32, or exFAT (not APFS or HFS+)
- Mounted and visible in Finder

### Homebrew Not Installed
If you don't have Homebrew, install it first:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Or install `fatsort` manually from: https://fatsort.sourceforge.io/

## Safety Notes

- The script unmounts the drive during sorting (required for raw disk access)
- Always ensure no files are being used from the drive before sorting
- The sorting process only modifies directory entry order, not file contents
- Your files remain safe and intact during the sorting process

## Technical Details

- Uses `fatsort` under the hood for FAT filesystem manipulation
- Requires raw device access (hence sudo requirement)
- Automatically detects FAT12, FAT16, FAT32, and exFAT filesystems
- Provides real-time progress output during sorting

## License

This script is a wrapper around the `fatsort` utility. Please refer to fatsort's license for the underlying tool.

## Contributing

Issues and pull requests are welcome. Please ensure any modifications maintain macOS compatibility.
