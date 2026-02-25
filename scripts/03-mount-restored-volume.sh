#!/bin/bash
# Part 3: Mount restored volume on EC2-B or EC2-C

set -e

echo "=== Mount Restored Volume Script ==="
echo "Use this on EC2-B or EC2-C to mount volume created from snapshot"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "Please run as root or with sudo"
    exit 1
fi

DEVICE="/dev/nvme1n1"  # Adjust based on attachment
MOUNT_POINT="/restored"

echo "Available devices:"
lsblk
echo ""

if [ ! -b "$DEVICE" ]; then
    echo "Error: Device $DEVICE not found"
    echo "Please adjust DEVICE variable in script"
    exit 1
fi

echo "Step 1: Creating mount point..."
mkdir -p "$MOUNT_POINT"

echo "Step 2: Mounting volume..."
mount "$DEVICE" "$MOUNT_POINT"

echo "Step 3: Verifying data..."
ls -lh "$MOUNT_POINT"
echo ""
echo "Content of poc.txt:"
cat "$MOUNT_POINT/poc.txt"

echo ""
echo "=== Mount Complete ==="
df -h "$MOUNT_POINT"
echo ""
echo "Data successfully restored from snapshot!"
