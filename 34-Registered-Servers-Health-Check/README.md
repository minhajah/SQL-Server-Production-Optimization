# Module 34 – Registered Servers Health Check

## Overview

Optional manual SSMS monitoring extension to the original 33-module roadmap. SQL Server 2019/2022 on Windows; standalone and Always On validation pending. No persistent objects or configuration changes. Use dedicated monitoring connections.

## Quick Start – Daily Monitoring Workflow

**Run 26 first → run 25 only on affected instances → use Check_ID to select the individual diagnostic script → verify the finding.** Script 24 is optional for detailed assessment. Do not execute all 26 scripts routinely.

| Step | Script / action | When to use |
|---:|---|---|
| 1 | [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql) | Every morning across registered instances. Verify connectivity and check coverage. |
| 2 | [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql) | On instances with CRITICAL, ERROR, WARNING or REVIEW findings. Identify Check_ID, Item and Finding. |
| 3 | Individual diagnostic script (see next section) | Only for the relevant Check_ID on the affected instance. |
| 4 | [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) | Optional: when complete detailed findings are needed. |
| 5 | Rerun relevant diagnostic and summary | After approved corrective action; confirm improvement. |

### How to read the summary (Script 26)

| Column | Meaning |
|---|---|
| Checks_Returned | Distinct monitoring categories returned; expected 13, not 13 passed checks. |
| Errors | Number of collection error findings. |
| Critical_Findings | Number of critical findings. |
| Warnings | Number of warning findings. |
| Review_Findings | Number of findings requiring verification. |
| Status | Overall status: CRITICAL > ERROR > WARNING > REVIEW > NO FLAGGED FINDINGS. |

**NO FLAGGED FINDINGS:** No routine follow-up is required for the covered checks if all intended instances responded and coverage is verified. This is not a guarantee of overall health. Missing servers, missing categories and collection errors require investigation.

**Example:** `13 | 0 | 0 | 26 | 1 | WARNING` means 13 categories returned, zero collection errors, zero critical findings, 26 warnings and one review finding. Run Script 25; if it returns Check_ID 07, 08, 12 and 18, run only the corresponding four diagnostic scripts from the table below. Counts are findings, not necessarily unique issues.


## Check ID Reference and DBA Troubleshooting

Use this guide with [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) and [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql). `Check_ID` identifies the monitoring category, not a native SQL Server error number. `Item` identifies the affected database, file, session or component; `Finding` provides the evidence. The consolidated reports cover 13 categories. Multiple findings can belong to one category.

### Check ID troubleshooting matrix

| Check ID | Monitoring category / diagnostic script | Trigger or observation (Revision 3) | Investigation / recommended DBA action |
|---:|---|---|---|
| 01 | [Server Connectivity](01-Server-Connectivity.sql) | INFO: version, CPU, RAM and SQL start time; REVIEW if no rows | Compare registered and connected counts; verify DNS, network, SQL service and login for missing instances. Check unexpected restarts. An unreachable instance cannot return a finding. |
| 02 | [SQL Service Status](02-SQL-Service-Status.sql) | WARNING: service status not Running | Identify affected service and expected startup policy; SQL Agent or other services may intentionally be stopped. Check service logs and approved change history; do not restart automatically. |
| 03 | [Database Status](03-Database-Status.sql) | ONLINE = OK; OFFLINE/RESTORING = REVIEW; other non-online states = CRITICAL | Confirm intended restore/offline activity; for recovery pending or suspect, inspect storage, SQL error logs and AG status. Escalate unexpected unavailability; do not detach or force repair. |
| 04 | [Always On Health](04-Always-On-Health.sql) | CRITICAL: suspended, not synchronizing or disconnected; WARNING: unhealthy synchronization or send/redo queue >1,048,576 KB; REVIEW: missing health or coverage | Verify replica role, availability mode, connectivity, send/redo rates, disk capacity and errors. An asynchronous replica need not be SYNCHRONIZED. Do not force failover or resume blindly. HADR disabled is informational. |
| 05 | [Disk Space](05-Disk-Space.sql) | CRITICAL: free <10%; WARNING: free <20% | Check free GB, growth rate, data/log autogrowth and volume ownership; coordinate capacity expansion or approved cleanup with infrastructure. Only SQL file volumes are covered. Do not delete database files. |
| 07 | [Transaction Log Utilization](07-Transaction-Log-Utilization.sql) | CRITICAL: >=95% used with non-NOTHING/unknown reuse wait or no estimated growable files; WARNING: >=90% otherwise | Check free log MB, log_reuse_wait_desc, last log backup, active transactions, AG queues and file growth/max size. For LOG_BACKUP verify PPDM and backup execution. Do not shrink or switch recovery model as a quick fix. |
| 08 | [Backup Status](08-Backup-Status.sql) | REVIEW by default for missing/stale local history, AG databases or non-online databases; WARNING for eligible standalone databases with authoritative local history and unmet policy; OK if local criteria met | Verify last successful full/differential/log backups in PPDM and across replicas; confirm exclusions and recovery model. Example limits: full 8 days, log 120 min, differential 26 hours (disabled by default). Confirm restoreability separately. |
| 09 | [SQL Agent Job Failures](09-SQL-Agent-Job-Failures.sql) | WARNING: failed job outcome within last 24 hours of visible retained history | Review job and failed step messages, subsequent successful runs, schedule and impact. Resolve root cause before approved rerun. INFO with no failures is not proof of complete job visibility. |
| 10 | [CPU Scheduler Pressure](10-CPU-Scheduler-Pressure.sql) | WARNING: total runnable tasks > visible online scheduler count; CPU ring-buffer estimate INFO or REVIEW if invalid/stale (>180 seconds) | Repeat samples during workload; inspect [high-resource queries](16-High-Resource-Queries.sql), plans, logical reads and waits. Correlate with OS/hypervisor CPU before requesting additional vCPU. |
| 11 | [Memory Pressure](11-Memory-Pressure.sql) | WARNING: OS/SQL low-memory signal or pending memory grants >0 | Review sustained pending grants, OS available memory, SQL max memory, PLE trends and expensive queries. High RAM usage alone is not pressure; do not raise memory limits without OS headroom. |
| 12 | [Blocking and Long-Running Queries](12-Blocking-Long-Running-Queries.sql) | WARNING: blocked request or blocker; REVIEW: other matching long-running requests (>300,000 ms); INFO: confirmed nonblocking CDC WAITFOR with zero open transactions | Identify head blocker, session owner, query, transaction age and wait type. Confirm CDC job identity and open transactions. Check sleeping blockers separately; report is limited to matching active requests (top 50). Never kill sessions based on elapsed time alone. |
| 14 | [TempDB Utilization](14-TempDB-Utilization.sql) | INFO: allocated data, unallocated space, version store and internal objects; no utilization warning threshold in consolidated report | Check remaining data/log capacity, version store growth, long transactions and tempdb contention; inspect file layout and disk headroom. INFO does not rule out pressure. |
| 18 | [I/O Latency](18-IO-Latency.sql) | WARNING: current read/write >30 ms with >=10 operations in that direction; REVIEW: invalid sample or high historical latency (>30 ms with >=100 historical operations) and insufficient current activity; INFO: low activity otherwise | Identify database, logical file, type and physical volume. Repeat 30-second samples under representative workload; correlate with PAGEIOLATCH, WRITELOG and OS/storage metrics. Escalate sustained latency with evidence, not historical averages alone. |

### Status interpretation

| Status | Meaning | DBA action |
|---|---|---|
| CRITICAL | Critical configured condition | Investigate immediately; assess availability, impact and growth headroom; escalate as needed. |
| ERROR | Collection failed | Read the error in Finding; check permissions, version and query compatibility. Do not interpret as a failed database or a passed check. |
| WARNING | Configured threshold or condition triggered | Investigate and confirm current impact before remediation. |
| REVIEW | Context, coverage or additional evidence required | Verify applicability, policy and permissions; do not dismiss automatically. |
| INFO | Observation, possibly requiring trend review | Record baseline; informational status does not guarantee health. |
| OK | Current check criteria met | No immediate action for that check; coverage and timing limitations still apply. |

### Example findings and actions

Illustrative values only; not production inventory.

| Check ID | Example finding | Next action |
|---:|---|---|
| 07 | Log used 99%; reuse wait LOG_BACKUP | Immediate check of backup completion, free log MB and disk/autogrowth capacity. |
| 08 | No local full/log history | Reconcile PPDM and AG replica history; do not assume backup failure or ignore an unverified backup. |
| 18 | Historical write 230 ms; fewer than 10 current writes | Repeat sampling under workload; current sustained latency is not established. |
| 12 | WAITFOR for days; confirmed CDC capture, no blocking or open transactions | INFO under Revision 3; verify capture health and do not terminate normal CDC processing. |

### Follow-up, tracking and verification

1. Run [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql). Verify all intended instances connected and 13 categories returned per instance. A category can return ERROR or REVIEW, so the count is not a pass count.
2. Prioritize CRITICAL findings and collection ERRORs, then WARNING and REVIEW. Summary precedence is CRITICAL > ERROR > WARNING > REVIEW > NO FLAGGED FINDINGS. Counts refer to findings, not unique root causes.
3. Run [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql) on affected instances/groups. Use Check_ID and Item to select the diagnostic script above.
4. Run [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) only when full details are required. Each report independently collects data, including the 30-second I/O sample; results may differ between runs.
5. Record server, capture UTC, Check_ID, item, status, evidence, owner, next action and resolution. Export approved results internally; never publish production details on public GitHub.
6. After an approved corrective action, rerun the relevant diagnostic and confirm improvement. Keep unresolved findings open and escalate according to operational policy.

### Additional diagnostic scripts (not daily Check IDs)

These scripts are available for follow-up, but their numbers are not returned as Check_ID values in the current consolidated reports.

| Script | When to use |
|---|---|
| [06-Database-File-Allocation.sql](06-Database-File-Allocation.sql) | Disk/file allocation, growth configuration and file inventory; allocation is not internal free space. |
| [13-Deadlock-History.sql](13-Deadlock-History.sql) | Investigate deadlocks; limited ring-buffer retention, not complete daily history. |
| [15-Critical-SQL-Server-Errors.sql](15-Critical-SQL-Server-Errors.sql) | Investigate SQL errors and recovery issues on one instance; current log size guard (50 MB), not a complete daily error history. |
| [16-High-Resource-Queries.sql](16-High-Resource-Queries.sql) | CPU, reads and duration investigation; cached totals are cumulative and incomplete. |
| [17-Wait-Statistics.sql](17-Wait-Statistics.sql) | Investigate resource bottlenecks; compare intervals rather than treating cumulative totals as current pressure. |
| [19-Database-Growth-Baseline.sql](19-Database-Growth-Baseline.sql) | Capture allocation baseline and compare saved exports over time. |
| [20-Maintenance-Job-Status.sql](20-Maintenance-Job-Status.sql) | Review maintenance job outcomes and investigate failures. |
| [21-Integrity-Check-Status.sql](21-Integrity-Check-Status.sql) | Review recorded integrity-check status; verify maintenance evidence. Do not launch CHECKDB across all production instances automatically. |
| [22-Configuration-Review.sql](22-Configuration-Review.sql) | Review configuration against approved baseline; do not apply changes automatically. |
| [23-Security-Review.sql](23-Security-Review.sql) | Review login/security findings with approved access inventory. |

## Execution Instructions

Register physical instances in SSMS (Ctrl+Alt+G), group by environment/site, right-click group > New Query. Enable merged results. Start with one UAT instance. Compare connected server count against inventory; unreachable instances do not return rows. Run 26 for summary, 25 for exceptions and 24 for details as needed (each independently collects the same 13 daily checks; avoid running all three routinely).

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

## Collection Output

Individual checks now use typed, metric-specific columns. Enable SSMS Add server name to results, especially for 07 (native DBCC output) and 15 (native procedure output). Scripts 24–25 retain Server_Name, Capture_Time_UTC, Check_ID, Status, Item, Finding. Script 26 returns a separate single-row summary; 25 may return no rows when no flags exist. This is not the central collector or assessment contract; an adapter would be required for integration. INFO is observational, REVIEW is incomplete coverage/context, and ERROR is collection failure. No flags do not certify health.

## Revision 3 – production pilot feedback

- 07 uses DBCC LOGSPACE with a session-local table variable to join reuse and growth metadata. >=95% with non-NOTHING reuse wait or no estimated growth capacity is CRITICAL; >=90% is WARNING. Growth capacity is an estimate, not a guarantee; volume space can change and file caps apply.
- 08 and 24–26 use the same configurable backup thresholds: full 8 days, log 120 minutes, differential 26 hours (disabled by default). Local history is not authoritative by default; missing/stale local history is REVIEW, never a confirmed PPDM failure. Set @RSLocalHistoryAuthoritative=1 only after validating that local history is authoritative for standalone databases. AG always requires reconciliation. Backup timestamps are server-local. Local history is not proof of restoreability or backup chain integrity.
- 12 uses the CDC capture job ID from msdb.dbo.cdc_jobs and SQL Agent program name; only unblocked, nonblocking WAITFOR with zero open transactions is INFO. Other sessions remain visible. Requires visibility of CDC job metadata; if identity does not match, retain REVIEW.
- 18 and 24–26 take two file DMV snapshots 30 seconds apart using a session-local table variable. Current warning: >30 ms with >=10 operations in that direction. High historical latency with insufficient current activity remains REVIEW. Invalid samples remain REVIEW. Short samples are not evidence of sustained latency; repeat under workload. Snapshot file churn can limit coverage. No workload is generated.
- 24–26 retain the original 13 checks and output schemas. Run one report at a time; each now includes a 30-second WAITFOR. Do not run all three routinely.
- Revision 3 is statically reviewed, not SQL Server runtime validated. The prior pilot results do not validate the new code.

## Production Safety

- Read-only diagnostics, session-local temporary tables in 24–26; scripts 07, 15 and 18 use table variables for log metadata, log size validation and I/O sampling, no application table scans or remediation.
- Dedicated connections; lock timeout 5 seconds and low deadlock priority do not bound total query duration.
- SQL Server 2019 VIEW SERVER STATE; SQL Server 2022 appropriate VIEW SERVER PERFORMANCE STATE / VIEW SERVER SECURITY STATE, msdb job visibility and error-log access as applicable. Verify permissions; do not grant sysadmin just for monitoring.
- Deadlock ring buffer is limited retention. Error log reads only current log after a 50 MB size check (file can grow after check); severity text requires review; script 15 searches the entire current log (not a 24-hour filter) and is for single-instance execution only. Run these separately, not as routine multi-server queries until tested.

## Limitations

Daily scripts cover 01–05, 07–12, 14 and 18 only. Other scripts are independent. Backup history is local msdb only; reconcile PPDM and other AG replicas; initial 8-day full/2-hour log thresholds are examples, not policy. CPU ring-buffer estimates and scheduler snapshots are not sustained averages. I/O reports include both current interval measurements and cumulative history; plan-cache totals are cumulative. Disk scope is SQL file volumes. Job history is visibility/retention dependent. Data allocation is not internal free space. Historical growth, recent query deltas, full 24-hour deadlock/error history, HTML and central integration remain pending.

## Validation Status

Revision 2: direct diagnostic queries for 01–14 and 16–23, guarded log read for 15, corrected conversions in 24–26. Static source review and archive verification only. SQL compilation, runtime, overhead, permission checks and production approval remain pending. See [Validation Checklist](Validation-Checklist.md).

Part of the SQL Server Production Optimization Framework.

## Production validation reminder

This is a documentation-only troubleshooting guide for Revision 3. Thresholds are implementation defaults, not universal SLAs. Validate against the organization's backup and capacity policies. SQL runtime validation and production approval remain required; do not execute remediation commands across Registered Servers groups.

## Revision 2 notes (historical; superseded where Revision 3 differs)

- Individual queries do not use CREATE TABLE. 07 uses read-only DBCC SQLPERF(LOGSPACE); see 03 for log reuse waits. 15 uses a table variable (tempdb-backed) for log inventory. 24–26 retain temporary staging for per-check failure isolation.
- Run in a dedicated monitoring connection; individual queries report native errors. Empty result sets are not proof of health.
- The daily scripts retain the original 13-check coverage and example thresholds. AG backups always require cross-replica/PPDM reconciliation.
- CPU ring-buffer values are best-effort and not a supported performance SLA.
- Do not run all groups until standalone and AG UAT validation succeeds.
