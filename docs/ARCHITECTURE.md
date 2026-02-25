# Architecture and Design

## Overview

This POC demonstrates the complete lifecycle of AWS EBS volumes and snapshots across availability zones and regions.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         AWS Region: eu-west-2 (London)                  │
│                                                                         │
│  ┌───────────────────────────────────────────────────────────────────┐ │
│  │              Availability Zone: eu-west-2a                        │ │
│  │                                                                   │ │
│  │  ┌─────────────────────────┐                                     │ │
│  │  │   EC2-A (Server-1)      │                                     │ │
│  │  │   ┌─────────────────┐   │                                     │ │
│  │  │   │ /dev/xvda       │   │  Root Volume (8GB)                  │ │
│  │  │   │ (Root EBS)      │   │                                     │ │
│  │  │   └─────────────────┘   │                                     │ │
│  │  │   ┌─────────────────┐   │                                     │ │
│  │  │   │ /dev/xvdf       │   │  Data Volume                        │ │
│  │  │   │ (Data EBS)      │   │  Initial: 10GB → Resized: 20GB     │ │
│  │  │   │ /data           │   │                                     │ │
│  │  │   └─────────────────┘   │                                     │ │
│  │  └───────────┬─────────────┘                                     │ │
│  │              │                                                    │ │
│  │              │ ① Create Snapshot                                 │ │
│  │              ▼                                                    │ │
│  └──────────────────────────────────────────────────────────────────┘ │
│                                                                         │
│         ┌────────────────────────────────────┐                         │
│         │     EBS Snapshot (Region-scoped)   │                         │
│         │     snap-001 (20GB)                │                         │
│         │     Stored in S3 (incremental)     │                         │
│         └────────┬───────────────────────────┘                         │
│                  │                                                      │
│                  │ ② Create Volume (same AZ)                           │
│                  ▼                                                      │
│  ┌───────────────────────────────────────────────────────────────────┐ │
│  │              Availability Zone: eu-west-2a                        │ │
│  │                                                                   │ │
│  │         ┌─────────────────┐                                       │ │
│  │         │ New EBS Volume  │  Created from snapshot                │ │
│  │         │ (20GB)          │                                       │ │
│  │         └────────┬────────┘                                       │ │
│  │                  │                                                │ │
│  │                  │ ③ Attach                                       │ │
│  │                  ▼                                                │ │
│  │  ┌─────────────────────────┐                                     │ │
│  │  │   EC2-B (Server-2)      │                                     │ │
│  │  │   ┌─────────────────┐   │                                     │ │
│  │  │   │ /dev/xvdg       │   │  Restored Volume                    │ │
│  │  │   │ /restored       │   │  Same data as EC2-A                 │ │
│  │  │   └─────────────────┘   │                                     │ │
│  │  └─────────────────────────┘                                     │ │
│  └───────────────────────────────────────────────────────────────────┘ │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
                                 │
                                 │ ④ Copy Snapshot (Cross-Region)
                                 ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                    AWS Region: eu-central-1 (Frankfurt)                 │
│                                                                         │
│         ┌────────────────────────────────────┐                         │
│         │  Copied EBS Snapshot (Region-scoped)│                        │
│         │  snap-002 (20GB)                   │                         │
│         │  Encrypted with KMS (optional)     │                         │
│         └────────┬───────────────────────────┘                         │
│                  │                                                      │
│                  │ ⑤ Create Volume (any AZ in this region)             │
│                  ▼                                                      │
│  ┌───────────────────────────────────────────────────────────────────┐ │
│  │              Availability Zone: eu-central-1a                     │ │
│  │                                                                   │ │
│  │         ┌─────────────────┐                                       │ │
│  │         │ DR EBS Volume   │  Created from copied snapshot         │ │
│  │         │ (20GB)          │                                       │ │
│  │         └────────┬────────┘                                       │ │
│  │                  │                                                │ │
│  │                  │ ⑥ Attach                                       │ │
│  │                  ▼                                                │ │
│  │  ┌─────────────────────────┐                                     │ │
│  │  │   EC2-C (Server-3-DR)   │                                     │ │
│  │  │   ┌─────────────────┐   │                                     │ │
│  │  │   │ /dev/xvdh       │   │  DR Volume                          │ │
│  │  │   │ /dr             │   │  Same data, different region        │ │
│  │  │   └─────────────────┘   │                                     │ │
│  │  └─────────────────────────┘                                     │ │
│  └───────────────────────────────────────────────────────────────────┘ │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

## Component Descriptions

### EBS Volumes
- **Scope**: Availability Zone (AZ-bound)
- **Attachment**: Can only attach to EC2 instances in the same AZ
- **Types**: gp3 (general purpose SSD) used in this POC
- **Characteristics**:
  - Block-level storage
  - Persistent (survives instance termination if configured)
  - Can be resized online
  - Can be encrypted

### EBS Snapshots
- **Scope**: Region (region-bound)
- **Storage**: Stored in S3 (managed by AWS)
- **Characteristics**:
  - Incremental backups
  - Point-in-time copies
  - Can create volumes in any AZ within the region
  - Can be copied to other regions
  - Can be shared with other AWS accounts

### Data Flow

1. **Volume Creation & Expansion**
   - Create 10GB volume → Attach to EC2-A
   - Format with ext4 → Mount at /data
   - Write data (200MB + metadata)
   - Expand to 20GB online
   - Grow filesystem without unmounting

2. **Same-AZ Migration**
   - Snapshot volume on EC2-A
   - Create new volume from snapshot (same AZ)
   - Attach to EC2-B
   - Mount and access same data

3. **Cross-Region DR**
   - Copy snapshot to destination region
   - Create volume in destination region (any AZ)
   - Attach to EC2-C
   - Mount and access same data

## Key Constraints

### Volume Attachment Rules
- Standard EBS volumes (gp2, gp3, io1, io2): **One instance at a time**
- Multi-Attach (io1/io2 only): Multiple instances (requires cluster-aware filesystem)

### Geographic Boundaries
- **Volume**: Cannot move across AZs directly (must use snapshot)
- **Snapshot**: Cannot move across regions directly (must copy)

### Performance Considerations
- Snapshot creation: I/O intensive, may impact application performance
- First write to restored volume: Lazy loading from S3 (slight latency)
- Cross-region copy: Network transfer time depends on size

## Security Architecture

### Encryption
```
┌─────────────────────────────────────────────────────────────┐
│                    Encryption Flow                          │
│                                                             │
│  Unencrypted Volume                                         │
│         │                                                   │
│         │ Create Snapshot                                   │
│         ▼                                                   │
│  Unencrypted Snapshot                                       │
│         │                                                   │
│         │ Copy with Encryption                              │
│         ▼                                                   │
│  Encrypted Snapshot (KMS Key: Region-1)                     │
│         │                                                   │
│         │ Copy to Region-2 (Re-encrypt)                     │
│         ▼                                                   │
│  Encrypted Snapshot (KMS Key: Region-2)                     │
│         │                                                   │
│         │ Create Volume                                     │
│         ▼                                                   │
│  Encrypted Volume                                           │
└─────────────────────────────────────────────────────────────┘
```

### IAM Permissions Required
- `ec2:CreateVolume`
- `ec2:AttachVolume`
- `ec2:DetachVolume`
- `ec2:CreateSnapshot`
- `ec2:CopySnapshot`
- `ec2:ModifyVolume`
- `kms:CreateGrant` (for encrypted volumes)
- `kms:Decrypt` (for encrypted snapshots)
- `kms:Encrypt` (for creating encrypted volumes)

## Disaster Recovery Architecture

### RTO/RPO Considerations

```
┌──────────────────────────────────────────────────────────────┐
│                    DR Scenarios                              │
│                                                              │
│  Scenario 1: AZ Failure                                      │
│  ├─ Detection: 1-5 minutes                                   │
│  ├─ Volume Creation: 1-3 minutes                             │
│  ├─ Instance Launch: 2-5 minutes                             │
│  └─ RTO: ~10 minutes, RPO: Last snapshot                     │
│                                                              │
│  Scenario 2: Region Failure                                  │
│  ├─ Detection: 5-15 minutes                                  │
│  ├─ Snapshot Copy: Already done (async)                      │
│  ├─ Volume Creation: 1-3 minutes                             │
│  ├─ Instance Launch: 2-5 minutes                             │
│  └─ RTO: ~20 minutes, RPO: Last snapshot copy                │
│                                                              │
│  Scenario 3: Data Corruption                                 │
│  ├─ Detection: Variable (minutes to hours)                   │
│  ├─ Identify Good Snapshot: Manual                           │
│  ├─ Volume Creation: 1-3 minutes                             │
│  └─ RTO: Variable, RPO: Snapshot frequency                   │
└──────────────────────────────────────────────────────────────┘
```

## Cost Architecture

### Storage Costs (eu-west-2 pricing example)

```
Component                    Cost/Month (20GB)
─────────────────────────────────────────────
EBS gp3 Volume              $1.60
EBS Snapshot (first)        $1.00
EBS Snapshot (incremental)  $0.10-0.50 (depends on changes)
Cross-region transfer       $0.02/GB = $0.40
Snapshot in 2nd region      $1.00
─────────────────────────────────────────────
Total (2 regions, 1 vol)    ~$4.50/month
```

### Optimization Strategies
1. Delete old snapshots (use lifecycle policies)
2. Use incremental snapshots (automatic)
3. Compress data before snapshotting
4. Use Data Lifecycle Manager (DLM) for automation

## Scalability Considerations

### Limits (per region, default)
- EBS volumes: 5,000
- EBS snapshots: 10,000
- Concurrent snapshot copies: 20
- Volume size: 64 TiB (gp3)

### Best Practices for Scale
1. Tag everything (volumes, snapshots, instances)
2. Use naming conventions
3. Automate with AWS Backup or DLM
4. Monitor with CloudWatch
5. Use AWS Organizations for multi-account

## Monitoring Architecture

### Key Metrics to Monitor

```
CloudWatch Metrics:
├─ VolumeReadBytes/VolumeWriteBytes
├─ VolumeReadOps/VolumeWriteOps
├─ VolumeThroughputPercentage
├─ VolumeIdleTime
├─ BurstBalance (for gp2)
└─ SnapshotAge (custom metric)

CloudWatch Alarms:
├─ High I/O latency
├─ Low burst balance
├─ Snapshot age > 24 hours
└─ Volume utilization > 80%
```

## Automation Architecture

### Recommended Automation Flow

```
┌─────────────────────────────────────────────────────────────┐
│                  Automated Backup Flow                      │
│                                                             │
│  CloudWatch Event (Schedule)                                │
│         │                                                   │
│         ▼                                                   │
│  Lambda Function (Create Snapshot)                          │
│         │                                                   │
│         ├─> Tag snapshot with retention policy              │
│         ├─> Copy to DR region (if configured)               │
│         └─> Send SNS notification                           │
│                                                             │
│  CloudWatch Event (Daily)                                   │
│         │                                                   │
│         ▼                                                   │
│  Lambda Function (Cleanup Old Snapshots)                    │
│         │                                                   │
│         └─> Delete snapshots older than retention period    │
└─────────────────────────────────────────────────────────────┘
```

## References

- [AWS EBS Architecture](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/AmazonEBS.html)
- [EBS Snapshot Architecture](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/EBSSnapshots.html)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)
