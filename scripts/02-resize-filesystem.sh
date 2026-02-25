#!/bin/bash
# Part 2: Resize filesystem after EBS volume expansion

set -e

echo "=== EBS Filesystem Resize Script ==="
echo "Run this AFTER increasing volume size in AWS Console"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "Please run as root or with sudo"
    exit 1
fi

DEVICE="/dev/nvme1n1"  # Adjust as needed
MOUNT_POINT="/data"

echo "Current disk layout:"
lsblk
echo ""
df -h "$MOUNT_POINT"
echo ""

# Check if device has partition
if [ -b "${DEVICE}p1" ]; then
    echo "Step 1: Growing partition..."
    growpart "$DEVICE" 1
    RESIZE_DEVICE="${DEVICE}p1"
else
    RESIZE_DEVICE="$DEVICE"
fi

echo "Step 2: Detecting filesystem type..."
FS_TYPE=$(blkid -s TYPE -o value "$RESIZE_DEVICE")

echo "Filesystem type: $FS_TYPE"

if [ "$FS_TYPE" = "ext4" ] || [ "$FS_TYPE" = "ext3" ]; then
    echo "Step 3: Resizing ext4 filesystem..."
    resize2fs "$RESIZE_DEVICE"
elif [ "$FS_TYPE" = "xfs" ]; then
    echo "Step 3: Resizing xfs filesystem..."
    xfs_growfs "$MOUNT_POINT"
else
    echo "Error: Unsupported filesystem type: $FS_TYPE"
    exit 1
fi

echo ""
echo "=== Resize Complete ==="
df -h "$MOUNT_POINT"
echo ""
echo "Filesystem has been expanded successfully!"
