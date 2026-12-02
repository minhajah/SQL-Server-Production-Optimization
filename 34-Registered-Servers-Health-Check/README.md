# Module 34 – Registered Servers Health Check

## Overview

Optional manual SSMS monitoring extension to the original 33-module roadmap. SQL Server 2019/2022 on Windows; standalone and Always On validation pending. No persistent objects or configuration changes. Use dedicated monitoring connections.

## Scripts

| Script | Description | Frequency |
|---|---|---|
| [01-Server-Connectivity.sql](01-Server-Connectivity.sql) | Server Connectivity | Daily (Proposed) |
| [02-SQL-Service-Status.sql](02-SQL-Service-Status.sql) | SQL Service Status | Daily (Proposed) |
| [03-Database-Status.sql](03-Database-Status.sql) | Database Status | Daily (Proposed) |
| [04-Always-On-Health.sql](04-Always-On-Health.sql) | Always On Health | Daily (Proposed) |
| [05-Disk-Space.sql](05-Disk-Space.sql) | Disk Space | Daily (Proposed) |
| [06-Database-File-Allocation.sql](06-Database-File-Allocation.sql) | Database File Allocation | On demand |
| [07-Transaction-Log-Utilization.sql](07-Transaction-Log-Utilization.sql) | Transaction Log Utilization | Daily (Proposed) |
| [08-Backup-Status.sql](08-Backup-Status.sql) | Backup Status | Daily (Proposed) |
| [09-SQL-Agent-Job-Failures.sql](09-SQL-Agent-Job-Failures.sql) | SQL Agent Job Failures | Daily (Proposed) |
| [10-CPU-Scheduler-Pressure.sql](10-CPU-Scheduler-Pressure.sql) | CPU Scheduler Pressure | Daily (Proposed) |
| [11-Memory-Pressure.sql](11-Memory-Pressure.sql) | Memory Pressure | Daily (Proposed) |
| [12-Blocking-Long-Running-Queries.sql](12-Blocking-Long-Running-Queries.sql) | Blocking Long Running Queries | Daily (Proposed) |
| [13-Deadlock-History.sql](13-Deadlock-History.sql) | Deadlock History | On demand |
| [14-TempDB-Utilization.sql](14-TempDB-Utilization.sql) | TempDB Utilization | Daily (Proposed) |
| [15-Critical-SQL-Server-Errors.sql](15-Critical-SQL-Server-Errors.sql) | Critical SQL Server Errors | On demand |
| [16-High-Resource-Queries.sql](16-High-Resource-Queries.sql) | High Resource Queries | On demand |
| [17-Wait-Statistics.sql](17-Wait-Statistics.sql) | Wait Statistics | On demand |
| [18-IO-Latency.sql](18-IO-Latency.sql) | IO Latency | Daily (Proposed) |
| [19-Database-Growth-Baseline.sql](19-Database-Growth-Baseline.sql) | Database Growth Baseline | On demand |
| [20-Maintenance-Job-Status.sql](20-Maintenance-Job-Status.sql) | Maintenance Job Status | Daily (Proposed) |
| [21-Integrity-Check-Status.sql](21-Integrity-Check-Status.sql) | Integrity Check Status | On demand |
| [22-Configuration-Review.sql](22-Configuration-Review.sql) | Configuration Review | On demand |
| [23-Security-Review.sql](23-Security-Review.sql) | Security Review | On demand |
| [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) | Daily Health Check | Daily (Proposed) |
| [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql) | Daily Exception Report | Daily (Proposed) |
| [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql) | Server Health Summary | Daily (Proposed) |

## Execution Instructions

Register physical instances in SSMS (Ctrl+Alt+G), group by environment/site, right-click group > New Query. Enable merged results. Start with one UAT instance. Compare connected server count against inventory; unreachable instances do not return rows. Run 26 for summary, 25 for exceptions and 24 for details as needed (each independently collects the same 13 daily checks; avoid running all three routinely).

## Production Safety

- Read-only diagnostics, session-local temporary tables in 24–26 only; script 15 uses a table variable to guard log size, no application table scans or remediation.
- Dedicated connections; lock timeout 5 seconds and low deadlock priority do not bound total query duration.
- SQL Server 2019 VIEW SERVER STATE; SQL Server 2022 appropriate VIEW SERVER PERFORMANCE STATE / VIEW SERVER SECURITY STATE, msdb job visibility and error-log access as applicable. Verify permissions; do not grant sysadmin just for monitoring.
- Deadlock ring buffer is limited retention. Error log reads only current log after a 50 MB size check (file can grow after check); severity text requires review; script 15 searches the entire current log (not a 24-hour filter) and is for single-instance execution only. Run these separately, not as routine multi-server queries until tested.

## Collection Output

Individual checks now use typed, metric-specific columns. Enable SSMS Add server name to results, especially for 07 (native DBCC output) and 15 (native procedure output). Scripts 24–25 retain Server_Name, Capture_Time_UTC, Check_ID, Status, Item, Finding. Script 26 returns a separate single-row summary; 25 may return no rows when no flags exist. This is not the central collector or assessment contract; an adapter would be required for integration. INFO is observational, REVIEW is incomplete coverage/context, and ERROR is collection failure. No flags do not certify health.

## Limitations

Daily scripts cover 01–05, 07–12, 14 and 18 only. Other scripts are independent. Backup history is local msdb only; reconcile PPDM and other AG replicas; initial 8-day full/2-hour log thresholds are examples, not policy. CPU ring-buffer estimates and scheduler snapshots are not sustained averages. I/O and plan-cache totals are cumulative. Disk scope is SQL file volumes. Job history is visibility/retention dependent. Data allocation is not internal free space. Historical growth, recent query deltas, full 24-hour deadlock/error history, HTML and central integration remain pending.

## Validation Status

Revision 2: direct diagnostic queries for 01–14 and 16–23, guarded log read for 15, corrected conversions in 24–26. Static source review and archive verification only. SQL compilation, runtime, overhead, permission checks and production approval remain pending. See [Validation Checklist](Validation-Checklist.md).

Part of the SQL Server Production Optimization Framework.

## Revision 2 notes

- Individual queries do not use CREATE TABLE. 07 uses read-only DBCC SQLPERF(LOGSPACE); see 03 for log reuse waits. 15 uses a table variable (tempdb-backed) for log inventory. 24–26 retain temporary staging for per-check failure isolation.
- Run in a dedicated monitoring connection; individual queries report native errors. Empty result sets are not proof of health.
- The daily scripts retain the original 13-check coverage and example thresholds. AG backups always require cross-replica/PPDM reconciliation.
- CPU ring-buffer values are best-effort and not a supported performance SLA.
- Do not run all groups until standalone and AG UAT validation succeeds.

## Revision 3 – production pilot feedback

- 07 uses DBCC LOGSPACE with a session-local table variable to join reuse and growth metadata. >=95% with non-NOTHING reuse wait or no estimated growth capacity is CRITICAL; >=90% is WARNING. Growth capacity is an estimate, not a guarantee; volume space can change and file caps apply.
- 08 and 24–26 use the same configurable backup thresholds: full 8 days, log 120 minutes, differential 26 hours (disabled by default). Local history is not authoritative by default; missing/stale local history is REVIEW, never a confirmed PPDM failure. Set @RSLocalHistoryAuthoritative=1 only after validating that local history is authoritative for standalone databases. AG always requires reconciliation. Backup timestamps are server-local. Local history is not proof of restoreability or backup chain integrity.
- 12 uses the CDC capture job ID from msdb.dbo.cdc_jobs and SQL Agent program name; only unblocked, nonblocking WAITFOR with zero open transactions is INFO. Other sessions remain visible. Requires visibility of CDC job metadata; if identity does not match, retain REVIEW.
- 18 and 24–26 take two file DMV snapshots 30 seconds apart using a session-local table variable. Current warning: >30 ms with >=10 operations in that direction. High historical latency with insufficient current activity remains REVIEW. Invalid samples remain REVIEW. Short samples are not evidence of sustained latency; repeat under workload. Snapshot file churn can limit coverage. No workload is generated.
- 24–26 retain the original 13 checks and output schemas. Run one report at a time; each now includes a 30-second WAITFOR. Do not run all three routinely.
- Revision 3 is statically reviewed, not SQL Server runtime validated. The prior pilot results do not validate the new code.
