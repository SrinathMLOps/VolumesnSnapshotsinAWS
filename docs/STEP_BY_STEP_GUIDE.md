# Complete Step-by-Step POC Guide

This guide walks you through the entire POC from start to finish with detailed instructions.

## 🎯 Objective

Demonstrate complete EBS volume lifecycle: creation, expansion, snapshotting, cross-AZ migration, and cross-region DR.

## ⏱️ Estimated Time

- Setup: 15 minutes
- Part 1-2: 20 minutes
- Part 3: 15 minutes
- Part 4: 20 minutes
- Cleanup: 10 minutes

**Total: ~80 minutes**

---

## 📋 Pre-Flight Checklist

- [ ] AWS Account with EC2 permissions
- [ ] SSH key pair created in target region
- [ ] AWS CLI installed (optional)
- [ ] Terminal/SSH client ready
- [ ] Note your chosen regions (e.g., eu-west-2, eu-central-1)

---

## Part 0: Initial Setup (15 minutes)

### Step 0.1: Launch EC2-A (Server-1)

1. Open AWS Console → EC2 → **Launch Instance**
2. Configure:
   - Name: `POC-Server-1`
   - AMI: **Amazon Linux 2** (or Ubuntu 22.04)
   - Instance type: **t2.micro** (free tier)
   - Key pair: Select your SSH key
   - Network: Default VPC
   - **Important**: Note the Availability Zone (e.g., `eu-west-2a`)
3. Click **Launch Instance**
4. Wait for instance to be "Running"
5. Note the **Public IP** for SSH access

### Step 0.2: Create Data Volume

1. EC2 Console → **Volumes** → **Create Volume**
2. Configure:
   - Volume type: **gp3**
   - Size: **10 GiB**
   - Availability Zone: **Same as EC2-A** (e.g., eu-west-2a)
   - Tags: Name = `POC-Data-Volume`
3. Click **Create Volume**
4. Wait for state: "Available"

### Step 0.3: Attach Volume to EC2-A

1. Select the volume → **Actions** → **Attach Volume**
2. Instance: Select `POC-Server-1`
3. Device name: `/dev/sdf` (AWS may show it differently inside OS)
4. Click **Attach**
5. Wait for state: "In-use"

### Step 0.4: SSH into EC2-A

```bash
ssh -i your-key.pem ec2-user@<PUBLIC-IP>
# For Ubuntu: ssh -i your-key.pem ubuntu@<PUBLIC-IP>
```

---

## Part 1: Format and Mount Volume (20 minutes)

### Step 1.1: Identify the Device

```bash
lsblk
```

Look for the new device (likely `nvme1n1` or `xvdf`). It should be 10GB with no mount point.

### Step 1.2: Run Setup Script

```bash
# Download the setup script
curl -O https://raw.githubusercontent.com/SrinathMLOps/VolumesnSnapshotsinAWS/main/scripts/01-setup-volume.sh

# Make executable
chmod +x 01-setup-volume.sh

# Run (adjust DEVICE variable if needed)
sudo ./01-setup-volume.sh
```

**Or manually:**

```bash
# Format
sudo mkfs -t ext4 /dev/nvme1n1

# Mount
sudo mkdir -p /data
sudo mount /dev/nvme1n1 /data

# Create demo data
sudo bash -c 'echo "Hello from EC2-A - $(date)" > /data/poc.txt'
sudo dd if=/dev/urandom of=/data/bigfile.bin bs=1M count=200 status=progress

# Get UUID
sudo blkid /dev/nvme1n1

# Add to fstab
sudo nano /etc/fstab
# Add: UUID=xxxxx  /data  ext4  defaults,nofail  0  2

# Test
sudo umount /data
sudo mount -a
df -h /data
```

### Step 1.3: Verify

```bash
ls -lh /data
cat /data/poc.txt
df -h /data
```

✅ **Checkpoint**: You should see ~200MB file and poc.txt with "Hello from EC2-A"

---

## Part 2: Increase Volume Size (20 minutes)

### Step 2.1: Modify Volume in Console

1. EC2 Console → **Volumes** → Select `POC-Data-Volume`
2. **Actions** → **Modify Volume**
3. Change size: **10 → 20 GiB**
4. Click **Modify** → Confirm
5. Wait for state: "Optimizing" → "Completed" (can take 1-5 minutes)

### Step 2.2: Expand Filesystem

On EC2-A:

```bash
# Check current size
df -h /data
lsblk

# Download resize script
curl -O https://raw.githubusercontent.com/SrinathMLOps/VolumesnSnapshotsinAWS/main/scripts/02-resize-filesystem.sh
chmod +x 02-resize-filesystem.sh

# Run
sudo ./02-resize-filesystem.sh
```

**Or manually:**

```bash
# If partitioned
sudo growpart /dev/nvme1n1 1

# Resize filesystem
sudo resize2fs /dev/nvme1n1  # for ext4
# OR
sudo xfs_growfs /data  # for xfs

# Verify
df -h /data
```

### Step 2.3: Verify

```bash
df -h /data
# Should show ~20GB total
```

✅ **Checkpoint**: Volume expanded from 10GB to 20GB with no data loss

---

## Part 3: Snapshot and Restore (Same AZ) (15 minutes)

### Step 3.1: Create Consistent Snapshot

On EC2-A:

```bash
# Freeze filesystem
sudo sync
sudo fsfreeze -f /data
```

**In AWS Console (do this quickly):**
1. EC2 → **Volumes** → Select `POC-Data-Volume`
2. **Actions** → **Create Snapshot**
3. Description: `POC snapshot - same AZ restore`
4. Tags: Name = `poc-data-snap-001`
5. Click **Create Snapshot**

**Back on EC2-A:**

```bash
# Unfreeze
sudo fsfreeze -u /data
```

Wait for snapshot state: "Completed" (1-3 minutes for 20GB)

### Step 3.2: Launch EC2-B (Server-2)

1. EC2 Console → **Launch Instance**
2. Configure:
   - Name: `POC-Server-2`
   - Same AMI as Server-1
   - Instance type: t2.micro
   - **Critical**: Same Availability Zone as EC2-A (e.g., eu-west-2a)
3. Launch and wait for "Running"

### Step 3.3: Create Volume from Snapshot

1. EC2 → **Snapshots** → Select `poc-data-snap-001`
2. **Actions** → **Create Volume from Snapshot**
3. Configure:
   - Volume type: gp3
   - Size: 20 GiB (or larger)
   - **Availability Zone**: Same as EC2-B (eu-west-2a)
   - Tags: Name = `POC-Restored-Volume`
4. Click **Create Volume**

### Step 3.4: Attach to EC2-B

1. Select `POC-Restored-Volume` → **Actions** → **Attach Volume**
2. Instance: `POC-Server-2`
3. Device: `/dev/sdg`
4. Click **Attach**

### Step 3.5: Mount and Verify

SSH into EC2-B:

```bash
ssh -i your-key.pem ec2-user@<EC2-B-PUBLIC-IP>

# Check device
lsblk

# Mount
sudo mkdir -p /restored
sudo mount /dev/nvme1n1 /restored  # adjust device name

# Verify data
ls -lh /restored
cat /restored/poc.txt
```

✅ **Checkpoint**: You should see the same files from EC2-A, including "Hello from EC2-A"

---

## Part 4: Cross-Region Copy (20 minutes)

### Step 4.1: Copy Snapshot to Another Region

1. EC2 Console → **Snapshots** → Select `poc-data-snap-001`
2. **Actions** → **Copy Snapshot**
3. Configure:
   - Destination region: **eu-central-1** (Frankfurt) or your choice
   - Description: `POC snapshot - cross-region DR`
   - Encryption: (Optional) Enable with default KMS key
4. Click **Copy Snapshot**
5. Wait for completion (5-10 minutes for 20GB)

### Step 4.2: Switch to Destination Region

1. In AWS Console, change region to **eu-central-1** (top-right dropdown)
2. Go to EC2 → **Snapshots**
3. Find your copied snapshot

### Step 4.3: Launch EC2-C in Destination Region

1. EC2 → **Launch Instance**
2. Configure:
   - Name: `POC-Server-3-DR`
   - AMI: Amazon Linux 2
   - Instance type: t2.micro
   - **Region**: eu-central-1
   - **AZ**: eu-central-1a (any AZ in this region)
3. Launch

### Step 4.4: Create Volume from Copied Snapshot

1. EC2 (eu-central-1) → **Snapshots** → Select copied snapshot
2. **Actions** → **Create Volume from Snapshot**
3. Configure:
   - Availability Zone: Same as EC2-C (eu-central-1a)
   - Tags: Name = `POC-DR-Volume`
4. Click **Create Volume**

### Step 4.5: Attach to EC2-C

1. Select `POC-DR-Volume` → **Actions** → **Attach Volume**
2. Instance: `POC-Server-3-DR`
3. Device: `/dev/sdh`
4. Click **Attach**

### Step 4.6: Mount and Verify

SSH into EC2-C:

```bash
ssh -i your-key.pem ec2-user@<EC2-C-PUBLIC-IP>

# Mount
sudo mkdir -p /dr
sudo mount /dev/nvme1n1 /dr

# Verify
ls -lh /dr
cat /dr/poc.txt
```

✅ **Checkpoint**: Same data now accessible in a different region for DR

---

## 🧹 Cleanup (10 minutes)

### Important: Follow this order to avoid errors

1. **Unmount volumes on all instances**
   ```bash
   # On each instance
   sudo umount /data  # or /restored or /dr
   ```

2. **Detach volumes**
   - EC2 → Volumes → Select each attached volume → Actions → Detach

3. **Delete volumes**
   - Select volumes → Actions → Delete Volume

4. **Delete snapshots**
   - EC2 → Snapshots → Select snapshots → Actions → Delete Snapshot
   - Delete in both regions

5. **Terminate instances**
   - EC2 → Instances → Select instances → Instance State → Terminate

6. **Remove fstab entries** (if instances still running)
   ```bash
   sudo nano /etc/fstab
   # Remove the UUID line you added
   ```

---

## 🎓 Key Learnings

After completing this POC, you understand:

1. ✅ EBS volumes are **AZ-bound** (can only attach to instances in same AZ)
2. ✅ Snapshots are **region-bound** (can create volumes in any AZ within region)
3. ✅ Volume expansion is **online** and **non-destructive**
4. ✅ Cross-AZ migration requires: Snapshot → Create volume in target AZ → Attach
5. ✅ Cross-region DR requires: Copy snapshot → Create volume in destination region
6. ✅ Filesystem consistency matters for production snapshots
7. ✅ fstab persistence ensures mounts survive reboots

---

## 🚨 Common Issues and Solutions

### Issue: Device name mismatch
- **Problem**: Script uses `/dev/nvme1n1` but your system shows `/dev/xvdf`
- **Solution**: Run `lsblk` and adjust device names in scripts

### Issue: "No space left on device"
- **Problem**: Root volume full
- **Solution**: Use `df -h` to check, clean up or expand root volume

### Issue: Snapshot stuck in "Pending"
- **Problem**: Large volume or high I/O
- **Solution**: Wait longer (can take 10+ minutes for large volumes)

### Issue: Can't attach volume to instance
- **Problem**: Volume and instance in different AZs
- **Solution**: Create new volume from snapshot in correct AZ

### Issue: Mount fails with "wrong fs type"
- **Problem**: Filesystem not recognized
- **Solution**: Check with `sudo blkid /dev/nvme1n1` and install filesystem tools

---

## 📊 Cost Estimate (for POC)

- EC2 t2.micro (3 instances × 2 hours): ~$0.03
- EBS gp3 (60 GB-hours): ~$0.05
- Snapshots (20 GB × 2 regions × 1 day): ~$0.02
- Data transfer (cross-region): ~$0.02

**Total: ~$0.12** (assuming cleanup within 2 hours)

---

## 🎯 Next Steps

- Automate with AWS CLI/CloudFormation
- Implement AWS Backup for scheduled snapshots
- Add encryption with customer-managed KMS keys
- Test restore time objectives (RTO)
- Implement snapshot lifecycle policies

---

## 📚 References

- [AWS EBS User Guide](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/AmazonEBS.html)
- [EBS Snapshot Documentation](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/EBSSnapshots.html)
- [AWS Backup](https://aws.amazon.com/backup/)
