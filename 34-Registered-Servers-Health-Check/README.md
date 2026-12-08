# Module 34 – Registered Servers Health Check

## 3.0-H release candidate (not production approved)

Run Script 55 once per approved registered-server group, with merged results enabled and SSMS automatic server and login columns disabled. The export includes its own server identity. Compare against the expected server inventory separately. Use a dedicated SSMS window; some scripts leave session settings changed. Script 55 includes a 30-second I/O sample. Do not use V7 for this export. V8 is not yet built.

Daily IDs (35): 01, 02, 03, 04, 05, 07, 08, 09, 10, 11, 12, 13, 14, 18, 21, 22, 27, 28, 29, 39, 40, 41, 42, 43, 45, 48, 50, 51, 52, 53, 67, 69, 70, 71, 80. Check 80 checks local collection coverage, not server reachability or complete visibility.

## Script index

| Script | Use |
|---|---|
| [01-Server-Connectivity.sql](01-Server-Connectivity.sql) | Included in daily export; targeted standalone follow-up |
| [02-SQL-Service-Status.sql](02-SQL-Service-Status.sql) | Included in daily export; targeted standalone follow-up |
| [03-Database-Status.sql](03-Database-Status.sql) | Included in daily export; targeted standalone follow-up |
| [04-Always-On-Health.sql](04-Always-On-Health.sql) | Included in daily export; targeted standalone follow-up |
| [05-Disk-Space.sql](05-Disk-Space.sql) | Included in daily export; targeted standalone follow-up |
| [06-Database-File-Allocation.sql](06-Database-File-Allocation.sql) | Targeted diagnostic / policy review |
| [07-Transaction-Log-Utilization.sql](07-Transaction-Log-Utilization.sql) | Included in daily export; targeted standalone follow-up |
| [08-Backup-Status.sql](08-Backup-Status.sql) | Included in daily export; targeted standalone follow-up |
| [09-SQL-Agent-Job-Failures.sql](09-SQL-Agent-Job-Failures.sql) | Included in daily export; targeted standalone follow-up |
| [10-CPU-Scheduler-Pressure.sql](10-CPU-Scheduler-Pressure.sql) | Included in daily export; targeted standalone follow-up |
| [11-Memory-Pressure.sql](11-Memory-Pressure.sql) | Included in daily export; targeted standalone follow-up |
| [12-Blocking-Long-Running-Queries.sql](12-Blocking-Long-Running-Queries.sql) | Included in daily export; targeted standalone follow-up |
| [13-Deadlock-History.sql](13-Deadlock-History.sql) | Included in daily export; targeted standalone follow-up |
| [14-TempDB-Utilization.sql](14-TempDB-Utilization.sql) | Included in daily export; targeted standalone follow-up |
| [15-Critical-SQL-Server-Errors.sql](15-Critical-SQL-Server-Errors.sql) | Targeted diagnostic / policy review |
| [16-High-Resource-Queries.sql](16-High-Resource-Queries.sql) | Targeted diagnostic / policy review |
| [17-Wait-Statistics.sql](17-Wait-Statistics.sql) | Targeted diagnostic / policy review |
| [18-IO-Latency.sql](18-IO-Latency.sql) | Included in daily export; targeted standalone follow-up |
| [19-Database-Growth-Baseline.sql](19-Database-Growth-Baseline.sql) | Targeted diagnostic / policy review |
| [20-Maintenance-Job-Status.sql](20-Maintenance-Job-Status.sql) | Targeted diagnostic / policy review |
| [21-Integrity-Check-Status.sql](21-Integrity-Check-Status.sql) | Included in daily export; targeted standalone follow-up |
| [22-Configuration-Review.sql](22-Configuration-Review.sql) | Included in daily export; targeted standalone follow-up |
| [23-Security-Review.sql](23-Security-Review.sql) | Targeted diagnostic / policy review |
| [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) | SQL-only alternative, do not repeat routinely |
| [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql) | SQL-only alternative, do not repeat routinely |
| [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql) | SQL-only alternative, do not repeat routinely |
| [27-OS-Uptime-Assessment.sql](27-OS-Uptime-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) | Included in daily export; targeted standalone follow-up |
| [29-Cluster-Quorum-Assessment.sql](29-Cluster-Quorum-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [30-AG-Synchronization-Diagnostics.sql](30-AG-Synchronization-Diagnostics.sql) | Targeted diagnostic / policy review |
| [31-CPU-Root-Cause-Analysis.sql](31-CPU-Root-Cause-Analysis.sql) | Targeted diagnostic / policy review |
| [32-Memory-Root-Cause-Analysis.sql](32-Memory-Root-Cause-Analysis.sql) | Targeted diagnostic / policy review |
| [33-Storage-Performance-Diagnostics.sql](33-Storage-Performance-Diagnostics.sql) | Targeted diagnostic / policy review |
| [34-TempDB-Diagnostics.sql](34-TempDB-Diagnostics.sql) | Targeted diagnostic / policy review |
| [35-Transaction-Log-Diagnostics.sql](35-Transaction-Log-Diagnostics.sql) | Targeted diagnostic / policy review |
| [36-Blocking-Root-Cause-Analysis.sql](36-Blocking-Root-Cause-Analysis.sql) | Targeted diagnostic / policy review |
| [37-Query-Performance-Diagnostics.sql](37-Query-Performance-Diagnostics.sql) | Targeted diagnostic / policy review |
| [38-Backup-Failure-Diagnostics.sql](38-Backup-Failure-Diagnostics.sql) | Targeted diagnostic / policy review |
| [39-Maintenance-Coverage-Assessment.sql](39-Maintenance-Coverage-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [40-Database-Corruption-Assessment.sql](40-Database-Corruption-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [41-Database-File-Growth-Assessment.sql](41-Database-File-Growth-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [42-SQL-Error-Log-Assessment.sql](42-SQL-Error-Log-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [43-SQL-Agent-Alert-Assessment.sql](43-SQL-Agent-Alert-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [44-Database-Recovery-Readiness.sql](44-Database-Recovery-Readiness.sql) | Targeted diagnostic / policy review |
| [45-Database-Configuration-Assessment.sql](45-Database-Configuration-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [46-Statistics-Health-Assessment.sql](46-Statistics-Health-Assessment.sql) | Targeted diagnostic / policy review |
| [47-Index-Health-Assessment.sql](47-Index-Health-Assessment.sql) | Targeted diagnostic / policy review |
| [48-Query-Store-Assessment.sql](48-Query-Store-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [49-Connection-and-Session-Assessment.sql](49-Connection-and-Session-Assessment.sql) | Targeted diagnostic / policy review |
| [50-AG-Failover-Readiness.sql](50-AG-Failover-Readiness.sql) | Included in daily export; targeted standalone follow-up |
| [51-SQL-Server-Security-Assessment.sql](51-SQL-Server-Security-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [52-SQL-Server-Patch-Compliance.sql](52-SQL-Server-Patch-Compliance.sql) | Included in daily export; targeted standalone follow-up |
| [53-Scheduled-Job-Duration-Assessment.sql](53-Scheduled-Job-Duration-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [54-Resource-Capacity-Assessment.sql](54-Resource-Capacity-Assessment.sql) | Targeted diagnostic / policy review |
| [55-Daily-Health-Export.sql](55-Daily-Health-Export.sql) | Daily export |
| [56-AG-Transport-Performance-Diagnostics.sql](56-AG-Transport-Performance-Diagnostics.sql) | Targeted diagnostic / policy review |
| [57-Always-On-Health-XE-Analysis.sql](57-Always-On-Health-XE-Analysis.sql) | Targeted diagnostic / policy review |
| [58-AG-Endpoint-Connectivity.ps1](58-AG-Endpoint-Connectivity.ps1) | Targeted diagnostic / policy review |
| [59-DNS-Resolution-Diagnostics.ps1](59-DNS-Resolution-Diagnostics.ps1) | Targeted diagnostic / policy review |
| [60-Windows-Firewall-Diagnostics.ps1](60-Windows-Firewall-Diagnostics.ps1) | Targeted diagnostic / policy review |
| [61-TCP-Port-Process-Diagnostics.ps1](61-TCP-Port-Process-Diagnostics.ps1) | Targeted diagnostic / policy review |
| [62-Network-Adapter-Diagnostics.ps1](62-Network-Adapter-Diagnostics.ps1) | Targeted diagnostic / policy review |
| [63-Network-Routing-Diagnostics.ps1](63-Network-Routing-Diagnostics.ps1) | Targeted diagnostic / policy review |
| [64-Cluster-Network-Diagnostics.ps1](64-Cluster-Network-Diagnostics.ps1) | Targeted diagnostic / policy review |
| [65-Network-Packet-Capture.ps1](65-Network-Packet-Capture.ps1) | Approval only; writes trace files |
| [66-AG-Connection-Error-History.sql](66-AG-Connection-Error-History.sql) | Targeted diagnostic / policy review |
| [67-TDE-Status-Assessment.sql](67-TDE-Status-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [68-Orphaned-Users-Assessment.sql](68-Orphaned-Users-Assessment.sql) | Targeted diagnostic / policy review |
| [69-TDE-Certificate-Assessment.sql](69-TDE-Certificate-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [70-Worker-Thread-Pressure.sql](70-Worker-Thread-Pressure.sql) | Included in daily export; targeted standalone follow-up |
| [71-TLS-Connection-Assessment.sql](71-TLS-Connection-Assessment.sql) | Included in daily export; targeted standalone follow-up |
| [72-AG-Login-SID-Assessment.sql](72-AG-Login-SID-Assessment.sql) | Targeted diagnostic / policy review |
| [73-Identity-Capacity-Assessment.sql](73-Identity-Capacity-Assessment.sql) | Targeted diagnostic / policy review |
| [81-SQL-Instance-Utilization-Assessment.sql](81-SQL-Instance-Utilization-Assessment.sql) | Targeted diagnostic / policy review |
| [82-Database-Inactivity-Assessment.sql](82-Database-Inactivity-Assessment.sql) | Targeted diagnostic / policy review |
| [83-Application-Connection-Inventory.sql](83-Application-Connection-Inventory.sql) | Targeted diagnostic / policy review |
| [84-SQL-Agent-Business-Job-Utilization.sql](84-SQL-Agent-Business-Job-Utilization.sql) | Targeted diagnostic / policy review |
| [85-SQL-Installation-Discovery.ps1](85-SQL-Installation-Discovery.ps1) | Targeted diagnostic / policy review |
| [86-SQL-Instance-Decommissioning-Readiness.sql](86-SQL-Instance-Decommissioning-Readiness.sql) | Targeted diagnostic / policy review |
| [87-SQL-License-and-Resource-Utilization.sql](87-SQL-License-and-Resource-Utilization.sql) | Targeted diagnostic / policy review |

## Validation and interpretation

See [Group H validation](Work-Group-H-Validation.md), [data dictionary](Export-Data-Dictionary.md) and [headers](Export-Headers.csv). Earlier Group A–G notes document development changes and historical limitations; they are not current export instructions. ERROR means collection failure, not healthy. REVIEW means evidence or policy needs evaluation. Backup history does not prove recoverability; AG state does not prove network connectivity or failover safety. Never perform remediation based solely on one sample.
