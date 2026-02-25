# Production Readiness Checklist

This checklist covers the "missing pieces" that are often forgotten when implementing EBS volume management in production.

## 🔒 Security

### Encryption
- [ ] Enable EBS encryption by default in all regions
- [ ] Use customer-managed KMS keys (not AWS-managed)
- [ ] Implement key rotation policy (annual minimum)
- [ ] Grant cross-account KMS permissions for shared snapshots
- [ ] Encrypt snapshots when copying cross-region
- [ ] Document KMS key ARNs and aliases

### IAM Permissions
- [ ] Create least-privilege IAM policies for snapshot operations
- [ ] Separate roles for backup creation vs. restore operations
- [ ] Implement MFA for snapshot deletion
- [ ] Use IAM conditions to enforce encryption
- [ ] Audit IAM policies quarterly

### Access Control
- [ ] Implement snapshot sharing policies (if needed)
- [ ] Use AWS Organizations SCPs to prevent unencrypted volumes
- [ ] Enable CloudTrail logging for all EBS API calls
- [ ] Set up alerts for snapshot sharing events

---

## 💾 Data Consistency

### Application-Level Consistency
- [ ] Document freeze/thaw procedures for each application
- [ ] Test snapshot consistency with application teams
- [ ] Implement pre-snapshot scripts (database flush, app quiesce)
- [ ] Implement post-snapshot scripts (unfreeze, resume)
- [ ] Use AWS Backup for application-aware backups (if supported)

### Filesystem Consistency
- [ ] Always use `sync` before snapshots
- [ ] Use `fsfreeze` for critical filesystems
- [ ] Document maximum freeze time (< 30 seconds recommended)
- [ ] Test restore procedures regularly
- [ ] Verify data integrity after restore

### Database-Specific
- [ ] MySQL/MariaDB: Use `FLUSH TABLES WITH READ LOCK`
- [ ] PostgreSQL: Use `pg_start_backup()` / `pg_stop_backup()`
- [ ] MongoDB: Use `db.fsyncLock()` / `db.fsyncUnlock()`
- [ ] Oracle: Use RMAN or hot backup mode
- [ ] Document recovery procedures for each database

---

## 🔄 Automation

### Snapshot Scheduling
- [ ] Implement automated snapshot creation (AWS Backup or DLM)
- [ ] Define RPO requirements per application
- [ ] Schedule snapshots during low-traffic periods
- [ ] Implement snapshot verification (test restores)
- [ ] Document snapshot schedules

### Lifecycle Management
- [ ] Define retention policies (daily, weekly, monthly)
- [ ] Implement automated snapshot deletion
- [ ] Archive old snapshots to S3 (if needed)
- [ ] Tag snapshots with expiration dates
- [ ] Monitor snapshot age

### Cross-Region Replication
- [ ] Automate cross-region snapshot copies
- [ ] Define DR regions for each production region
- [ ] Implement copy verification
- [ ] Test cross-region restores quarterly
- [ ] Document RTO/RPO for DR scenarios

---

## 🏷️ Tagging Strategy

### Required Tags
- [ ] `Name`: Descriptive name
- [ ] `Environment`: prod/staging/dev
- [ ] `Application`: Application name
- [ ] `Owner`: Team or individual
- [ ] `CostCenter`: For chargeback
- [ ] `BackupPolicy`: Retention policy name
- [ ] `CreatedBy`: Automation tool or user
- [ ] `CreatedDate`: ISO 8601 timestamp

### Optional Tags
- [ ] `Compliance`: Regulatory requirements
- [ ] `DataClassification`: Public/internal/confidential
- [ ] `Project`: Project name
- [ ] `ExpirationDate`: For temporary resources

### Tag Enforcement
- [ ] Use AWS Config rules to enforce tagging
- [ ] Implement tag-based IAM policies
- [ ] Generate cost reports by tag
- [ ] Audit untagged resources monthly

---

## 📊 Monitoring and Alerting

### CloudWatch Metrics
- [ ] Monitor `VolumeReadBytes` / `VolumeWriteBytes`
- [ ] Monitor `VolumeReadOps` / `VolumeWriteOps`
- [ ] Monitor `VolumeThroughputPercentage`
- [ ] Monitor `VolumeIdleTime`
- [ ] Monitor `BurstBalance` (for gp2 volumes)

### CloudWatch Alarms
- [ ] Alert on high I/O latency (> 10ms)
- [ ] Alert on low burst balance (< 20%)
- [ ] Alert on snapshot failures
- [ ] Alert on snapshot age (> 24 hours)
- [ ] Alert on volume utilization (> 80%)

### Custom Metrics
- [ ] Snapshot creation duration
- [ ] Snapshot size vs. volume size (compression ratio)
- [ ] Cross-region copy duration
- [ ] Restore test success rate
- [ ] Cost per GB per month

### Logging
- [ ] Enable CloudTrail for all EBS API calls
- [ ] Log snapshot creation/deletion events
- [ ] Log volume attachment/detachment events
- [ ] Centralize logs in CloudWatch Logs or S3
- [ ] Retain logs per compliance requirements

---

## 💰 Cost Optimization

### Volume Optimization
- [ ] Right-size volumes (don't over-provision)
- [ ] Use gp3 instead of gp2 (cheaper, better performance)
- [ ] Delete unused volumes (unattached > 30 days)
- [ ] Downgrade volume types for non-critical workloads
- [ ] Monitor IOPS utilization (may be over-provisioned)

### Snapshot Optimization
- [ ] Delete old snapshots per retention policy
- [ ] Avoid duplicate snapshots (use DLM)
- [ ] Compress data before snapshotting (if possible)
- [ ] Use incremental snapshots (automatic)
- [ ] Review snapshot costs monthly

### Cross-Region Costs
- [ ] Minimize cross-region copies (only for DR)
- [ ] Use S3 for long-term archival (cheaper than snapshots)
- [ ] Consider AWS Backup for centralized cost management
- [ ] Monitor data transfer costs

### Cost Allocation
- [ ] Tag all resources for cost tracking
- [ ] Generate cost reports by application/team
- [ ] Implement chargeback or showback
- [ ] Set up billing alerts
- [ ] Review costs quarterly

---

## 🧪 Testing and Validation

### Restore Testing
- [ ] Test restores monthly (minimum)
- [ ] Document restore procedures
- [ ] Measure actual RTO (compare to target)
- [ ] Verify data integrity after restore
- [ ] Test cross-region restores

### Disaster Recovery Drills
- [ ] Conduct DR drills quarterly
- [ ] Test failover to DR region
- [ ] Measure failover time
- [ ] Document lessons learned
- [ ] Update runbooks after each drill

### Chaos Engineering
- [ ] Simulate AZ failure
- [ ] Simulate region failure
- [ ] Simulate snapshot corruption
- [ ] Simulate accidental deletion
- [ ] Document recovery procedures

---

## 📝 Documentation

### Runbooks
- [ ] Volume creation and attachment
- [ ] Volume expansion procedure
- [ ] Snapshot creation (manual)
- [ ] Snapshot restore procedure
- [ ] Cross-region failover procedure
- [ ] Rollback procedure

### Architecture Diagrams
- [ ] Current state architecture
- [ ] DR architecture
- [ ] Data flow diagrams
- [ ] Network topology

### Policies and Procedures
- [ ] Backup and retention policy
- [ ] Disaster recovery plan
- [ ] Change management process
- [ ] Incident response plan

---

## 🔍 Compliance and Auditing

### Regulatory Requirements
- [ ] Identify applicable regulations (GDPR, HIPAA, SOC2, etc.)
- [ ] Document data residency requirements
- [ ] Implement encryption at rest (required by most regulations)
- [ ] Implement encryption in transit
- [ ] Document data retention requirements

### Audit Trail
- [ ] Enable CloudTrail in all regions
- [ ] Log all snapshot operations
- [ ] Log all volume operations
- [ ] Implement log integrity validation
- [ ] Retain logs per compliance requirements (7 years for some)

### Access Reviews
- [ ] Review IAM permissions quarterly
- [ ] Review snapshot sharing permissions
- [ ] Review KMS key policies
- [ ] Document access review process

---

## 🚨 Incident Response

### Preparation
- [ ] Document incident response procedures
- [ ] Define severity levels
- [ ] Identify escalation contacts
- [ ] Create communication templates
- [ ] Conduct tabletop exercises

### Detection
- [ ] Implement automated alerting
- [ ] Monitor for anomalies
- [ ] Set up on-call rotation
- [ ] Document detection procedures

### Response
- [ ] Document triage procedures
- [ ] Define recovery procedures
- [ ] Implement rollback procedures
- [ ] Document communication plan
- [ ] Conduct post-incident reviews

---

## 📈 Performance Optimization

### Volume Performance
- [ ] Baseline I/O performance
- [ ] Monitor IOPS utilization
- [ ] Monitor throughput utilization
- [ ] Consider io2 for high-performance workloads
- [ ] Use EBS-optimized instances

### Snapshot Performance
- [ ] Schedule snapshots during low-traffic periods
- [ ] Use Fast Snapshot Restore (FSR) for critical volumes
- [ ] Pre-warm restored volumes (if not using FSR)
- [ ] Monitor snapshot creation time

---

## 🔧 Operational Excellence

### Change Management
- [ ] Document change approval process
- [ ] Test changes in non-production first
- [ ] Implement rollback procedures
- [ ] Communicate changes to stakeholders
- [ ] Document changes in CMDB

### Continuous Improvement
- [ ] Review incidents monthly
- [ ] Update runbooks based on lessons learned
- [ ] Optimize costs quarterly
- [ ] Review and update policies annually
- [ ] Conduct training for new team members

---

## ✅ Pre-Production Checklist

Before going to production, ensure:

- [ ] All security controls implemented
- [ ] Encryption enabled and tested
- [ ] Automated backups configured
- [ ] Retention policies defined and implemented
- [ ] Cross-region replication configured (if needed)
- [ ] Monitoring and alerting configured
- [ ] Restore procedures tested
- [ ] DR drill conducted
- [ ] Documentation complete
- [ ] Team trained
- [ ] Runbooks reviewed and approved
- [ ] Cost estimates reviewed
- [ ] Compliance requirements met
- [ ] Change request approved

---

## 📞 Support and Escalation

### AWS Support
- [ ] Document AWS Support plan (Business or Enterprise)
- [ ] Identify TAM (if Enterprise Support)
- [ ] Document support case procedures
- [ ] Test support response time

### Internal Escalation
- [ ] Define escalation matrix
- [ ] Document on-call procedures
- [ ] Implement paging system
- [ ] Conduct escalation drills

---

## 🎓 Training

### Team Training
- [ ] EBS fundamentals training
- [ ] Snapshot management training
- [ ] DR procedures training
- [ ] Incident response training
- [ ] Tool-specific training (AWS Backup, DLM, etc.)

### Documentation
- [ ] Create internal wiki
- [ ] Record training videos
- [ ] Maintain FAQ
- [ ] Document common issues and solutions

---

## 📅 Periodic Reviews

### Monthly
- [ ] Review snapshot age
- [ ] Review unattached volumes
- [ ] Review costs
- [ ] Test restores

### Quarterly
- [ ] Conduct DR drill
- [ ] Review IAM permissions
- [ ] Review and update documentation
- [ ] Review monitoring and alerting

### Annually
- [ ] Review and update policies
- [ ] Conduct comprehensive DR test
- [ ] Review compliance requirements
- [ ] Rotate KMS keys
- [ ] Conduct team training

---

## 🏆 Success Metrics

Track these metrics to measure success:

- **RTO**: Actual vs. target recovery time
- **RPO**: Actual vs. target data loss
- **Restore Success Rate**: % of successful restores
- **Snapshot Success Rate**: % of successful snapshots
- **Cost per GB**: Trend over time
- **Incident Count**: Trend over time
- **Mean Time to Recovery (MTTR)**: Trend over time

---

This checklist ensures you don't miss critical production considerations when implementing EBS volume management at scale.
