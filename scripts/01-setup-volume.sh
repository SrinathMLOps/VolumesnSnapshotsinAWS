#!/bin/bash
# Part 1: Format and mount EBS volume on EC2-A

set -e

echo "=== EBS Volume Setup Script ==="
echo "This script will format and mount a new EBS volume"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "Please run as root or with sudo"
    exit 1
fi

# Device name (adjust based on your system)
DEVICE="/dev/nvme1n1"  # Change to /dev/xvdf if needed
MOUNT_POINT="/data"

echo "Step 1: Checking if device exists..."
if [ ! -b "$DEVICE" ]; then
    echo "Error: Device $DEVICE not found"
    echo "Available devices:"
    lsblk
    exit 1
fi

echo "Step 2: Creating filesystem (ext4)..."
mkfs -t ext4 "$DEVICE"

echo "Step 3: Creating mount point..."
mkdir -p "$MOUNT_POINT"

echo "Step 4: Mounting volume..."
mount "$DEVICE" "$MOUNT_POINT"

echo "Step 5: Creating demo data..."
echo "Hello from EC2-A - $(date)" > "$MOUNT_POINT/poc.txt"
dd if=/dev/urandom of="$MOUNT_POINT/bigfile.bin" bs=1M count=200 status=progress

echo "Step 6: Setting up fstab for persistence..."
UUID=$(blkid -s UUID -o value "$DEVICE")
echo "UUID=$UUID  $MOUNT_POINT  ext4  defaults,nofail  0  2" >> /etc/fstab

echo "Step 7: Testing fstab..."
umount "$MOUNT_POINT"
mount -a

echo ""
echo "=== Setup Complete ==="
df -h "$MOUNT_POINT"
ls -lh "$MOUNT_POINT"
echo ""
echo "Volume is mounted at $MOUNT_POINT and will persist across reboots"
