# AWS EBS Volumes & Snapshots - Complete POC

A comprehensive, repeatable proof-of-concept demonstrating AWS EBS volume management, snapshots, cross-AZ and cross-region data migration.

## 🎯 What This POC Proves

1. ✅ **Increase existing EBS volume size** and grow filesystem (no data loss)
2. ✅ **Attach extra EBS volume** to instance, format, mount, and persist
3. ✅ **Move data to another instance** in same AZ using Snapshot → Volume → Attach
4. ✅ **Copy snapshot to another Region** and use it in any AZ of that region
5. ✅ **Production considerations**: consistency, fstab persistence, encryption/KMS, permissions, cleanup

## 📊 Architecture Overview

```
Region-1 (eu-west-2)
AZ-a (eu-west-2a)
┌─────────────────────────────┐
│   EC2-A (Server-1)          │
│   /dev/xvda  (root EBS)     │
│   /dev/xvdf  (data EBS 10GB)│
│         ↓ resize to 20GB    │
└─────────┬───────────────────┘
          │
          │ 1) Create snapshot
          ▼
    ┌──────────────┐
    │ EBS Snapshot │ (Region-scoped)
    │ snap-001     │
    └──────┬───────┘
           │
           ├─────────────────────────────┐
           │                             │
           │ 2) Create volume (same AZ)  │ 3) Copy to Region-2
           ▼                             ▼
    ┌──────────────┐              ┌──────────────┐
    │ New EBS Vol  │              │ Snapshot     │
    │ (eu-west-2a) │              │ (eu-central-1)│
    └──────┬───────┘              └──────┬───────┘
           │                             │
           │ 3) Attach                   │ 4) Create volume
           ▼                             ▼
┌─────────────────────────────┐   ┌─────────────────────────────┐
│   EC2-B (Server-2)          │   │   EC2-C (Server-3)          │
│   /dev/xvdg (restored vol)  │   │   /dev/xvdh (DR volume)     │
│   (eu-west-2a)              │   │   (eu-central-1a)           │
└─────────────────────────────┘   └─────────────────────────────┘
```

## 🔑 Key Concepts

- **EBS Volume**: AZ-bound (can only attach to instances in same AZ)
- **EBS Snapshot**: Region-bound (can create volumes in any AZ within that region)
- **Cross-AZ**: Snapshot → Create volume in target AZ → Attach
- **Cross-Region**: Copy snapshot → Create volume in destination region

## 📋 Prerequisites

- AWS Account with EC2 permissions
- AWS CLI configured (optional, for scripting)
- SSH key pair for EC2 access
- Basic Linux knowledge

## 🚀 POC Setup

### Assumptions
- **Region**: eu-west-2 (London)
- **AZ**: eu-west-2a
- **OS**: Amazon Linux 2 / Ubuntu
- **Storage**: EBS gp3 volumes

---

## Part 0: Create EC2 and Baseline Volume

### A) Launch EC2-A (Server-1)

1. EC2 Console → Launch instance
2. Choose **Amazon Linux 2** or **Ubuntu**
3. Note the **Availability Zone** (e.g., eu-west-2a)
4. Storage: Keep default root volume (8-30 GB)
5. Launch with your SSH key

### B) Create and Attach Data Volume

1. EC2 → Volumes → **Create volume**
   - Type: **gp3**
   - Size: **10 GiB**
   - AZ: **Same as EC2-A** (eu-west-2a)
2. Select volume → Actions → **Attach volume**
   - Instance: EC2-A
   - Device: `/dev/sdf`

---

## Part 1: Format + Mount Extra Volume (with Data)

SSH into EC2-A:

```bash
# 1) Identify disk
lsblk
# Look for nvme1n1 or xvdf

# 2) Create filesystem (EXT4)
sudo mkfs -t ext4 /dev/nvme1n1  # or /dev/xvdf

# 3) Create mount point and mount
sudo mkdir -p /data
sudo mount /dev/nvme1n1 /data
df -h

# 4) Create demo files
sudo bash -c 'echo "Hello from EC2-A" > /data/poc.txt'
sudo dd if=/dev/urandom of=/data/bigfile.bin bs=1M count=200 status=progress
ls -lh /data

# 5) Make persistent (fstab)
sudo blkid  # Copy UUID of your data volume

sudo nano /etc/fstab
# Add line (replace UUID):
# UUID=xxxxx-xxxx  /data  ext4  defaults,nofail  0  2

# Test fstab
sudo umount /data
sudo mount -a
df -h
```

✅ **Proven**: Attach + format + mount + persist + data creation

---

## Part 2: Increase EBS Volume Size (No Data Loss)

### A) Increase Size in AWS Console

1. EC2 → Volumes → Select data volume
2. Actions → **Modify volume**
3. Change size: **10 GiB → 20 GiB**
4. Confirm → Wait for "optimizing/completed"

### B) Expand Filesystem on EC2-A

```bash
# Check current size
lsblk
df -h

# If volume has partition (e.g., nvme1n1p1)
sudo growpart /dev/nvme1n1 1

# Grow filesystem
# For ext4:
sudo resize2fs /dev/nvme1n1  # or /dev/nvme1n1p1 if partitioned

# For xfs:
sudo xfs_growfs /data

# Verify
df -h /data
```

✅ **Proven**: Online scaling of EBS + filesystem expansion

---

## Part 3: Snapshot and Restore to Another Instance (Same AZ)

### A) Create Snapshot (with Consistency)

**Best practice for consistency:**

```bash
# On EC2-A
sudo sync
sudo fsfreeze -f /data
# Now create snapshot quickly in console
sudo fsfreeze -u /data
```

**In AWS Console:**
1. EC2 → Volumes → Select data volume
2. Actions → **Create snapshot**
3. Name: `poc-data-snap-001`
4. Create

### B) Launch EC2-B (Server-2) in Same AZ

1. Launch instance
2. **Ensure AZ is same as EC2-A** (eu-west-2a)

### C) Create Volume from Snapshot

1. EC2 → Snapshots → Select `poc-data-snap-001`
2. Actions → **Create volume from snapshot**
3. AZ: **eu-west-2a** (same as EC2-B)
4. Create

### D) Attach to EC2-B

1. EC2 → Volumes → Select newly created volume
2. Actions → **Attach volume**
3. Instance: EC2-B
4. Device: `/dev/sdg`

### E) Mount and Verify Data

SSH into EC2-B:

```bash
lsblk

sudo mkdir -p /restored
sudo mount /dev/nvme1n1 /restored  # adjust device name

ls -lh /restored
cat /restored/poc.txt
# Should show: "Hello from EC2-A"
```

✅ **Proven**: Same data appears on another instance via snapshot restore

---

## Part 4: Understanding Volume Attachment Rules

### Important Truth

**A single EBS volume can be attached to only ONE EC2 instance at a time** (for standard gp3/gp2/io1).

**To move data between instances:**
- Option 1: Unmount → Detach → Attach to new instance (downtime)
- Option 2: **Snapshot → New volume → Attach** (your POC approach, no downtime to source)

**Exception**: EBS Multi-Attach (io1/io2 only, requires cluster-aware filesystem)

---

## Part 5: Copy Snapshot to Another Region (DR Scenario)

### A) Copy Snapshot Cross-Region

1. EC2 → Snapshots → Select `poc-data-snap-001`
2. Actions → **Copy snapshot**
3. Destination region: **eu-central-1** (Frankfurt)
4. (Optional) Enable encryption with KMS
5. Copy

### B) Create Volume in Destination Region

1. Switch to **eu-central-1** region
2. EC2 → Snapshots → Find copied snapshot
3. Actions → **Create volume from snapshot**
4. Choose any AZ: **eu-central-1a**
5. Create

### C) Attach to EC2-C (in Destination Region)

1. Launch EC2-C in **eu-central-1a**
2. Attach the created volume
3. Mount and verify:

```bash
sudo mkdir -p /dr
sudo mount /dev/nvme1n1 /dr
ls -lh /dr
cat /dr/poc.txt
```

✅ **Proven**: Cross-region DR backup + restore

---

## 🔒 Production Considerations (The "Missing Pieces")

### 1. Permissions / Snapshot Sharing
- Share snapshots with other AWS accounts via **Snapshot permissions**
- Required for cross-account restore scenarios

### 2. Encryption + KMS
- Encrypted snapshots require KMS permissions in destination region/account
- When copying cross-region, you can re-encrypt with different KMS key
- Always encrypt production volumes

### 3. Cost & Lifecycle Management
- Snapshots are incremental (S3-backed) but still cost money
- Use **Data Lifecycle Manager (DLM)** for automated snapshot schedules + retention
- Delete old snapshots to control costs

### 4. Tagging Strategy
Tag all volumes and snapshots:
- `Name`: Descriptive name
- `App`: Application name
- `Env`: prod/dev/test
- `Owner`: Team/person
- `BackupPolicy`: Daily/weekly/monthly

### 5. Consistency Best Practices
- For databases: Use application-aware backups (e.g., MySQL dump before snapshot)
- For busy filesystems: Use `fsfreeze` or stop writes temporarily
- Consider AWS Backup service for automated, consistent backups

### 6. Cleanup After POC
```bash
# Detach volumes
# Delete test volumes
# Delete snapshots (careful: incremental chain)
# Terminate test instances
# Remove KMS keys if created
```

---

## 📝 Quick Reference Commands

### Volume Management
```bash
# List block devices
lsblk

# Check filesystem usage
df -h

# Get UUID for fstab
sudo blkid

# Format volume
sudo mkfs -t ext4 /dev/nvme1n1

# Mount volume
sudo mount /dev/nvme1n1 /data

# Grow filesystem (ext4)
sudo resize2fs /dev/nvme1n1

# Grow filesystem (xfs)
sudo xfs_growfs /data
```

### Consistency
```bash
# Freeze filesystem before snapshot
sudo fsfreeze -f /data

# Unfreeze after snapshot
sudo fsfreeze -u /data

# Sync cached writes
sudo sync
```

---

## 🎬 Complete POC Flow (Live Demo Script)

1. Launch EC2-A + attach new gp3 volume (10GB)
2. `mkfs` → mount `/data` → create files
3. Modify volume to 20GB → grow filesystem → show `df -h` increase
4. Create snapshot `snap-001`
5. Launch EC2-B in same AZ
6. Create volume from snapshot in same AZ → attach → mount `/restored` → show same files
7. Copy snapshot to another region → create volume → attach to EC2-C → mount → show files
8. Explain: "Volumes are AZ-bound, snapshots are region-bound"

---

## 📚 Additional Resources

- [AWS EBS Documentation](https://docs.aws.amazon.com/ebs/)
- [EBS Snapshot Best Practices](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ebs-creating-snapshot.html)
- [AWS Backup Service](https://aws.amazon.com/backup/)

---

## 🤝 Contributing

Feel free to submit issues or pull requests to improve this POC.

## 📄 License

MIT License - Feel free to use this for learning and training purposes.
