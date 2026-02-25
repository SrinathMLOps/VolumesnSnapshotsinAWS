#!/bin/bash
# Part 3: Create consistent snapshot (freeze filesystem)

set -e

echo "=== Consistent Snapshot Helper ==="
echo "This script freezes the filesystem for snapshot creation"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "Please run as root or with sudo"
    exit 1
fi

MOUNT_POINT="/data"

echo "Step 1: Syncing cached writes..."
sync

echo "Step 2: Freezing filesystem at $MOUNT_POINT..."
fsfreeze -f "$MOUNT_POINT"

echo ""
echo "✅ Filesystem is FROZEN"
echo ""
echo "NOW: Create snapshot in AWS Console (EC2 → Volumes → Create Snapshot)"
echo ""
read -p "Press ENTER after snapshot creation starts..."

echo ""
echo "Step 3: Unfreezing filesystem..."
fsfreeze -u "$MOUNT_POINT"

echo ""
echo "✅ Filesystem is UNFROZEN"
echo "Snapshot creation can continue in background"
