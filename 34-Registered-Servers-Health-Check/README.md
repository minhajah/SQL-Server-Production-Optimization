# Module 34 – Registered Servers Health Check

## Overview

Optional manual SSMS monitoring extension to the original 33-module roadmap. SQL Server 2019/2022 on Windows; standalone and Always On validation pending. No persistent objects or configuration changes. Use dedicated monitoring connections.

## Daily Excel workflow and Always On triage (AG revision)

Run [55-Daily-Health-Export.sql](55-Daily-Health-Export.sql) once across the accessible registered group, export CSV with headers, and import into DBA Priorities. The 105 SQL columns (106 including the SSMS server-name column), 20 Check IDs and `55-v2.0` schema identifier are unchanged. Check ID 04 appends diagnostic evidence to Finding without shifting any columns. Verify expected server coverage first. Use the Always On Analysis worksheet to group observations by AG, target replica and issue. It does not replace the raw database-level evidence. Multiple observations may describe the same database. Never treat a historical error or one snapshot as proof of an ongoing network incident.

| Evidence | Next investigation |
|---|---|
| Replica disconnected / not synchronizing | [04](04-Always-On-Health.sql), [28](28-Always-On-Endpoint-Diagnostics.sql), [66](66-AG-Connection-Error-History.sql); test both directions with [58](58-AG-Endpoint-Connectivity.ps1) |
| Suspended / database state | [30](30-AG-Synchronization-Diagnostics.sql), [15](15-Critical-SQL-Server-Errors.sql); verify cause before approved resume |
| Send queue | [30](30-AG-Synchronization-Diagnostics.sql), [56](56-AG-Transport-Performance-Diagnostics.sql); compare rates and multiple samples |
| Redo queue | [30](30-AG-Synchronization-Diagnostics.sql), [56](56-AG-Transport-Performance-Diagnostics.sql), [33](33-Storage-Performance-Diagnostics.sql) |
| Uncertain / resolving | [28](28-Always-On-Endpoint-Diagnostics.sql), [29](29-Cluster-Quorum-Assessment.sql), recheck from both replicas |
| Recurring connectivity failures | [57](57-Always-On-Health-XE-Analysis.sql), [59](59-DNS-Resolution-Diagnostics.ps1), [60](60-Windows-Firewall-Diagnostics.ps1), [61](61-TCP-Port-Process-Diagnostics.ps1), [62](62-Network-Adapter-Diagnostics.ps1), [63](63-Network-Routing-Diagnostics.ps1), [64](64-Cluster-Network-Diagnostics.ps1) |
| Packet capture (approval only) | [65](65-Network-Packet-Capture.ps1) starts a trace and writes files; not routine read-only monitoring. |

Healthy asynchronous SYNCHRONIZING is normal. Real NOT SYNCHRONIZING, suspension and DISCONNECTED remain critical. A single sample cannot establish duration. Queue estimates are approximate seconds at the reported rate, not guaranteed catch-up times; zero or missing rate means unavailable. Error timestamp is server-local and may be historical. Do not restart, remove an AG database, resume blindly or fail over based on one export. SQL diagnostics 56, 57 and 66 and PowerShell 58–65 are on demand; run network tests at both endpoint hosts. Missing remote DMV rows on a secondary do not alone prove disconnection.

## Quick Start – Daily Monitoring Workflow

**Run 26 first → run 25 only on affected instances → use Check_ID to select the individual diagnostic script → verify the finding.** Script 24 is optional for detailed assessment. Do not execute all diagnostic scripts routinely.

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
| Checks_Returned | Distinct monitoring categories returned; expected 20, not 20 passed checks. |
| Errors | Number of collection error findings. |
| Critical_Findings | Number of critical findings. |
| Warnings | Number of warning findings. |
| Review_Findings | Number of findings requiring verification. |
| Status | Overall status: CRITICAL > ERROR > WARNING > REVIEW > NO FLAGGED FINDINGS. |

**NO FLAGGED FINDINGS:** No routine follow-up is required for the covered checks if all intended instances responded and coverage is verified. This is not a guarantee of overall health. Missing servers, missing categories and collection errors require investigation.

**Example:** `20 | 0 | 0 | 26 | 1 | WARNING` means 20 categories returned, zero collection errors, zero critical findings, 26 warnings and one review finding. Run Script 25; if it returns Check_ID 07, 08, 12 and 18, run only the corresponding four diagnostic scripts from the table below. Counts are findings, not necessarily unique issues.


## Check ID Reference and DBA Troubleshooting

Use this guide with [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) and [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql). `Check_ID` identifies the monitoring category, not a native SQL Server error number. `Item` identifies the affected database, file, session or component; `Finding` provides the evidence. The consolidated reports cover 20 categories. Multiple findings can belong to one category.

### Check ID troubleshooting matrix

| Check ID | Monitoring category / diagnostic script | Trigger or observation (Revision 4) | Investigation / recommended DBA action |
|---:|---|---|---|
| 01 | [Server Connectivity](01-Server-Connectivity.sql) | INFO: version, CPU, RAM and SQL start time; REVIEW if no rows | Compare registered and connected counts; verify DNS, network, SQL service and login for missing instances. Check unexpected restarts. An unreachable instance cannot return a finding. |
| 02 | [SQL Service Status](02-SQL-Service-Status.sql) | WARNING: service status not Running | Identify affected service and expected startup policy; SQL Agent or other services may intentionally be stopped. Check service logs and approved change history; do not restart automatically. |
| 03 | [Database Status](03-Database-Status.sql) | ONLINE = OK; OFFLINE/RESTORING = REVIEW; other non-online states = CRITICAL | Confirm intended restore/offline activity; for recovery pending or suspect, inspect storage, SQL error logs and AG status. Escalate unexpected unavailability; do not detach or force repair. |
| 04 | [Always On Health](04-Always-On-Health.sql) | CRITICAL: suspended, not synchronizing or disconnected; WARNING: unhealthy synchronization or send/redo queue >1,048,576 KB; REVIEW: missing health or coverage | Verify replica role, availability mode, connectivity, send/redo rates, disk capacity and errors. For disconnected/not synchronizing replicas or connection timeouts, run [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) on both instances and follow the network investigation below. An asynchronous replica need not be SYNCHRONIZED. Do not force failover or resume blindly. HADR disabled is informational. |
| 05 | [Disk Space](05-Disk-Space.sql) | CRITICAL: free <10%; WARNING: free <20% | Check free GB, growth rate, data/log autogrowth and volume ownership; coordinate capacity expansion or approved cleanup with infrastructure. Only SQL file volumes are covered. Do not delete database files. |
| 07 | [Transaction Log Utilization](07-Transaction-Log-Utilization.sql) | CRITICAL: >=95% used with non-NOTHING/unknown reuse wait or no estimated growable files; WARNING: >=90% otherwise | Check free log MB, log_reuse_wait_desc, last log backup, active transactions, AG queues and file growth/max size. For LOG_BACKUP verify PPDM and backup execution. Do not shrink or switch recovery model as a quick fix. |
| 08 | [Backup Status](08-Backup-Status.sql) | REVIEW by default for missing/stale local history, AG databases or non-online databases; WARNING for eligible standalone databases with authoritative local history and unmet policy; OK if local criteria met | Verify last successful full/differential/log backups in PPDM and across replicas; confirm exclusions and recovery model. Example limits: full 8 days, log 120 min, differential 26 hours (disabled by default). Confirm restoreability separately. |
| 09 | [SQL Agent Job Failures](09-SQL-Agent-Job-Failures.sql) | WARNING: failed job outcome within last 24 hours of visible retained history | Review job and failed step messages, subsequent successful runs, schedule and impact. Resolve root cause before approved rerun. INFO with no failures is not proof of complete job visibility. |
| 10 | [CPU Scheduler Pressure](10-CPU-Scheduler-Pressure.sql) | WARNING: total runnable tasks > visible online scheduler count; CPU ring-buffer estimate INFO or REVIEW if invalid/stale (>180 seconds) | Repeat samples during workload; inspect [high-resource queries](16-High-Resource-Queries.sql), plans, logical reads and waits. Correlate with OS/hypervisor CPU before requesting additional vCPU. |
| 11 | [Memory Pressure](11-Memory-Pressure.sql) | WARNING: OS/SQL low-memory signal or pending memory grants >0 | Review sustained pending grants, OS available memory, SQL max memory, PLE trends and expensive queries. High RAM usage alone is not pressure; do not raise memory limits without OS headroom. |
| 12 | [Blocking and Long-Running Queries](12-Blocking-Long-Running-Queries.sql) | WARNING: blocked request or blocker; REVIEW: other matching long-running requests (>300,000 ms); REVIEW: possible CDC WAITFOR; verify identity manually | Identify head blocker, session owner, query, transaction age and wait type. Confirm CDC job identity and open transactions. Check sleeping blockers separately; report is limited to matching active requests (top 50). Never kill sessions based on elapsed time alone. |
| 14 | [TempDB Utilization](14-TempDB-Utilization.sql) | INFO: allocated data, unallocated space, version store and internal objects; no utilization warning threshold in consolidated report | Check remaining data/log capacity, version store growth, long transactions and tempdb contention; inspect file layout and disk headroom. INFO does not rule out pressure. |
| 18 | [I/O Latency](18-IO-Latency.sql) | WARNING: current read/write >30 ms with >=10 operations in that direction; REVIEW: invalid sample or high historical latency (>30 ms with >=100 historical operations) and insufficient current activity; INFO: low activity otherwise | Identify database, logical file, type and physical volume. Repeat 30-second samples under representative workload; correlate with PAGEIOLATCH, WRITELOG and OS/storage metrics. Escalate sustained latency with evidence, not historical averages alone. |
| 27 | [OS Uptime Assessment](27-OS-Uptime-Assessment.sql) | OK: <35 days; INFO: 35–<45; WARNING: 45–<90; CRITICAL: >=90 | Verify Windows patch completion and actual pending reboot with Infrastructure; arrange approved rolling maintenance after checking AG synchronization and cluster quorum. Never restart automatically. |
| 39 | [Maintenance Coverage Assessment](39-Maintenance-Coverage-Assessment.sql) | REVIEW: missing, disabled, unscheduled, stale or failed candidate jobs; missing/stale CHECKDB evidence | Verify job scope, actual schedules, Ola parameters, SSIS maintenance plans and external execution; run 20/21 and 08/38 as appropriate. Never create jobs or run CHECKDB automatically. |

| 40 | [Database Corruption Assessment](40-Database-Corruption-Assessment.sql) | Retained suspect page evidence | Verify error log and integrity history; no repair commands. |
| 41 | [Database File Growth Assessment](41-Database-File-Growth-Assessment.sql) | Restricted growth or low volume headroom | Verify file policy and internal free space; do not resize automatically. |
| 42 | [SQL Error Log Assessment](42-SQL-Error-Log-Assessment.sql) | Log >=100 MB warning, >=10 GB critical | Inventory only; coordinate retention and cycling. Do not read huge logs. |
| 48 | [Query Store Assessment](48-Query-Store-Assessment.sql) | Unexpected read-only/error or >=90% quota | Inspect actual/desired state; off may be intentional. |
| 53 | [Scheduled Job Duration Assessment](53-Scheduled-Job-Duration-Assessment.sql) | Running >=120 minutes (review) | Confirm normal duration and overlap; verify Agent status. |

### Advanced investigation – run only on the affected instance

After the basic Check ID script, use these follow-ups if the cause remains unclear. Scripts 28–38 return multiple result sets and are **not new daily Check IDs**. Execute separately on the affected instance(s), not on a multi-server group. Verify permissions, capture timestamps and repeat samples where needed. Do not publish internal results.

| Check ID | Follow-up SQL script | Investigation / next action |
|---|---|---|
| 04 | [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) | Check endpoint state, port, errors and bidirectional TCP connectivity. |
| 04 / 27 | [29-Cluster-Quorum-Assessment.sql](29-Cluster-Quorum-Assessment.sql) | Before rolling maintenance: quorum, votes and witness; confirm with Infra/WSFC. |
| 04 | [30-AG-Synchronization-Diagnostics.sql](30-AG-Synchronization-Diagnostics.sql) | Repeat queue samples; investigate suspended databases and recovery errors. |
| 10 | [31-CPU-Root-Cause-Analysis.sql](31-CPU-Root-Cause-Analysis.sql) | Repeat scheduler samples; correlate CPU with expensive requests and host metrics. |
| 11 | [32-Memory-Root-Cause-Analysis.sql](32-Memory-Root-Cause-Analysis.sql) | Verify sustained grants, OS pressure and memory configuration. |
| 18 / 05 | [33-Storage-Performance-Diagnostics.sql](33-Storage-Performance-Diagnostics.sql) | Compare interval latency, volume headroom and storage metrics. |
| 14 / 18 | [34-TempDB-Diagnostics.sql](34-TempDB-Diagnostics.sql) | Check tempdb space, file configuration and allocation waits. |
| 07 | [35-Transaction-Log-Diagnostics.sql](35-Transaction-Log-Diagnostics.sql) | Identify truncation holdup, growth limits and active transactions. |
| 12 | [36-Blocking-Root-Cause-Analysis.sql](36-Blocking-Root-Cause-Analysis.sql) | Trace blocker relationships and sleeping open transactions. |
| 10 / 11 / 12 | [37-Query-Performance-Diagnostics.sql](37-Query-Performance-Diagnostics.sql) | Identify expensive statements; inspect one selected cached plan if necessary. |
| 39 | [20-Maintenance-Job-Status.sql](20-Maintenance-Job-Status.sql) / [21-Integrity-Check-Status.sql](21-Integrity-Check-Status.sql) | Verify job details and integrity history. |
| 08 / 09 | [38-Backup-Failure-Diagnostics.sql](38-Backup-Failure-Diagnostics.sql) | Check local backup evidence and failed jobs; confirm PPDM catalog and restore readiness. |

### Windows maintenance verification (manual, on demand)

SQL uptime does not prove that a reboot is pending. Infra should verify the patch-management system and these common Windows indicators on each affected host. They are not exhaustive. Run PowerShell with approved permissions; do not enable xp_cmdshell or remote execution from SQL Server.

```powershell
Get-CimInstance Win32_OperatingSystem | Select-Object CSName,LastBootUpTime
Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
# On a WSFC node with FailoverClusters module and approved access:
Get-ClusterQuorum
Get-Cluster | Select-Object Name,DynamicQuorum,WitnessDynamicWeight
Get-ClusterNode | Select-Object Name,State,NodeWeight,DynamicWeight
```

An absent indicator is not proof of patch compliance. Never approve node shutdown based solely on SQL quorum metadata or uptime. For two-node clusters without a witness, explicitly verify the planned outage scenario with Infra before maintenance.

### Check ID 04 – Always On endpoint and network investigation

Use [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) when Check ID 04 reports DISCONNECTED / NOT SYNCHRONIZING or the SQL error log reports a replica connection timeout. This is an **on-demand follow-up**, not a new daily Check ID. Execute separately on both affected SQL instances; do not run the multi-result diagnostic across all production servers.

1. Verify the endpoint exists, is STARTED, and note the actual configured port and each replica endpoint URL. Compare last connection error timestamps with the incident time.
2. Check database suspension, state and queues. Secondary runtime metadata is limited to the local replica; inspect both sides.
3. On each replica **Windows host**, use PowerShell to inspect the local port and owning process. Replace the example port with the actual local endpoint port:

   ```powershell
   $Port = 5022
   Get-NetTCPConnection -LocalPort $Port | Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State,OwningProcess
   # Alternative:
   netstat -ano | findstr ":5022"
   ```

4. From Server 1 test Server 2, and from Server 2 test Server 1. Use the destination's actual configured endpoint hostname and port. Repeat with its intended IP address if the hostname test fails. Run these commands from the replica hosts, not the automation server.

   ```powershell
   Test-NetConnection -ComputerName '<peer-endpoint-hostname>' -Port 5022 -InformationLevel Detailed
   Test-NetConnection -ComputerName '<peer-endpoint-IP>' -Port 5022 -InformationLevel Detailed
   ```

5. On the destination host of a failed connection, inspect firewall profiles and explicit local-port rules (read-only, elevated access may be required):

   ```powershell
   Get-NetFirewallProfile | Select-Object Name,Enabled,DefaultInboundAction
   Get-NetFirewallPortFilter | Where-Object {$_.LocalPort -eq '5022'} | Get-NetFirewallRule | Select-Object DisplayName,Enabled,Direction,Action,Profile
   ```

   This rule listing is not an effective firewall-policy audit: ranges, Any-port rules, address scopes, profiles, application rules, IPsec, Group Policy and external firewalls may matter. Infra should verify both source outbound and destination inbound policies and the network path.

| Evidence | Next action |
|---|---|
| Endpoint missing/stopped or no matching listener | Review SQL configuration, startup errors and process ownership; no automatic endpoint restart. |
| Hostname fails but intended IP succeeds | Investigate DNS/address selection. |
| Server 1 → Server 2 fails; reverse succeeds; Server 2 endpoint started/listening | Escalate failed direction to Infra; check bind address, source outbound, destination inbound and network routing/firewall. Existing ESTABLISHED sessions do not prove new connections work. |
| Both directions fail | Investigate both endpoints and network paths. |
| Both TCP tests succeed but AG disconnected | Investigate endpoint authentication, effective permissions, service accounts, encryption, SQL errors and resource pressure; TCP success alone is not HADR authentication success. |
| Connectivity restored | Re-run 04 on affected instances; verify state, suspension and queue progress, then 26. Asynchronous healthy replicas may remain SYNCHRONIZING. |

Record timestamps, source/destination IPs, destination port, endpoint status, listener ownership, TCP test results and replica error details in an internal incident record. Do not publish production outputs to GitHub. Do not restart, force failover, remove/rejoin databases, change endpoint settings or firewall rules solely based on the diagnostic. Any corrective action requires approval and verification.

Microsoft reference: [Troubleshoot Always On availability groups configuration](https://learn.microsoft.com/en-us/sql/database-engine/availability-groups/windows/troubleshoot-always-on-availability-groups-configuration-sql-server) and [Availability replica is disconnected](https://learn.microsoft.com/en-us/troubleshoot/sql/database-engine/availability-groups/availability-replica-is-disconnected).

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
| 12 | WAITFOR for days; confirmed CDC capture, no blocking or open transactions | REVIEW until verified; verify capture health and do not terminate normal CDC processing. |

### Follow-up, tracking and verification

1. Run [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql). Verify all intended instances connected and 20 categories returned per instance. A category can return ERROR or REVIEW, so the count is not a pass count.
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
| [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) | Investigate replica endpoint, last connection error, suspension and transport (Check ID 04 follow-up). |

## Execution Instructions

Register physical instances in SSMS (Ctrl+Alt+G), group by environment/site, right-click group > New Query. Enable merged results. Start with one UAT instance. Compare connected server count against inventory; unreachable instances do not return rows. Run 26 for summary, 25 for exceptions and 24 for details as needed (each independently collects the same 20 daily checks; avoid running all three routinely).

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
| [27-OS-Uptime-Assessment.sql](27-OS-Uptime-Assessment.sql) | OS uptime and maintenance review | On demand (Check ID 27) |
| [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) | Always On endpoint and connection investigation | On demand (Check ID 04 follow-up) |
| [29-Cluster-Quorum-Assessment.sql](29-Cluster-Quorum-Assessment.sql) | Before rolling maintenance: quorum, votes and witness; confirm with Infra/WSFC. | On demand (Check ID 04 / 27 follow-up) |
| [30-AG-Synchronization-Diagnostics.sql](30-AG-Synchronization-Diagnostics.sql) | Repeat queue samples; investigate suspended databases and recovery errors. | On demand (Check ID 04 follow-up) |
| [31-CPU-Root-Cause-Analysis.sql](31-CPU-Root-Cause-Analysis.sql) | Repeat scheduler samples; correlate CPU with expensive requests and host metrics. | On demand (Check ID 10 follow-up) |
| [32-Memory-Root-Cause-Analysis.sql](32-Memory-Root-Cause-Analysis.sql) | Verify sustained grants, OS pressure and memory configuration. | On demand (Check ID 11 follow-up) |
| [33-Storage-Performance-Diagnostics.sql](33-Storage-Performance-Diagnostics.sql) | Compare interval latency, volume headroom and storage metrics. | On demand (Check ID 18 / 05 follow-up) |
| [34-TempDB-Diagnostics.sql](34-TempDB-Diagnostics.sql) | Check tempdb space, file configuration and allocation waits. | On demand (Check ID 14 / 18 follow-up) |
| [35-Transaction-Log-Diagnostics.sql](35-Transaction-Log-Diagnostics.sql) | Identify truncation holdup, growth limits and active transactions. | On demand (Check ID 07 follow-up) |
| [36-Blocking-Root-Cause-Analysis.sql](36-Blocking-Root-Cause-Analysis.sql) | Trace blocker relationships and sleeping open transactions. | On demand (Check ID 12 follow-up) |
| [37-Query-Performance-Diagnostics.sql](37-Query-Performance-Diagnostics.sql) | Identify expensive statements; inspect one selected cached plan if necessary. | On demand (Check ID 10 / 11 / 12 follow-up) |
| [38-Backup-Failure-Diagnostics.sql](38-Backup-Failure-Diagnostics.sql) | Check local backup evidence and failed jobs; confirm PPDM catalog and restore readiness. | On demand (Check ID 08 / 09 follow-up) |

## Collection Output

Individual checks now use typed, metric-specific columns. Enable SSMS Add server name to results, especially for 07 (native DBCC output) and 15 (native procedure output). Scripts 24–25 retain Server_Name, Capture_Time_UTC, Check_ID, Status, Item, Finding. Script 26 returns a separate single-row summary; 25 may return no rows when no flags exist. This is not the central collector or assessment contract; an adapter would be required for integration. INFO is observational, REVIEW is incomplete coverage/context, and ERROR is collection failure. No flags do not certify health.

## Advanced diagnostics extension (Scripts 29–38)

- Ten on-demand SQL scripts added; no changes to existing SQL files or the 20 daily checks.
- Script 33 uses a 30-second interval and a session-local table variable. Other new scripts do not explicitly create tables.
- SQL Server runtime validation, permissions and overhead verification remain pending. Script 37 ranks cached statements and may be moderately expensive on large plan caches; use only when needed.

## Revision 4 follow-up – Always On incident diagnostics

- Added Script 28 and the Check ID 04 network investigation runbook. No changes to daily reports, thresholds or 14-check coverage. Windows commands are manual, read-only and run on replica hosts; no PowerShell dependency for daily monitoring. Script 28 has multiple result sets and requires individual execution and UAT validation.

## Revision 4 – OS uptime and monthly patching review

- Script 01 adds estimated Windows boot time (UTC), Windows uptime and SQL uptime. Script 27 provides dedicated diagnosis; both use direct SELECT without temporary tables.
- Scripts 24–26 now include Check ID 27; expect 15 distinct categories. Summary columns remain unchanged. INFO findings are visible in 24 or 27, not in the exception report or summary flag counts.
- Default thresholds: INFO 35 days, WARNING 45 days, CRITICAL 90 days. Edit the three @RSUptime...Days variables consistently in 24–27 if policy changes. Thresholds are internal maintenance-review defaults, not vendor requirements or proof of service impact.
- Windows uptime uses ms_ticks; estimated boot UTC uses current UTC minus elapsed ticks. SQL uptime uses the difference between ms_ticks and sqlserver_start_time_ms_ticks. Confirm actual pending reboot and patch compliance through the OS/Infrastructure team; the scripts do not read registry or restart anything.
- Prior CDC and NULL aggregate fixes are retained. For two-node clusters, verify quorum and witness before any approved shutdown; validate secondary health and synchronization before planned failover.
- Revision 4 is not runtime validated. Test 01, 27 and 24–26 with actual monitoring credentials on UAT before production rollout.

## Revision 3 – production pilot feedback

- 07 uses DBCC LOGSPACE with a session-local table variable to join reuse and growth metadata. >=95% with non-NOTHING reuse wait or no estimated growth capacity is CRITICAL; >=90% is WARNING. Growth capacity is an estimate, not a guarantee; volume space can change and file caps apply.
- 08 and 24–26 use the same configurable backup thresholds: full 8 days, log 120 minutes, differential 26 hours (disabled by default). Local history is not authoritative by default; missing/stale local history is REVIEW, never a confirmed PPDM failure. Set @RSLocalHistoryAuthoritative=1 only after validating that local history is authoritative for standalone databases. AG always requires reconciliation. Backup timestamps are server-local. Local history is not proof of restoreability or backup chain integrity.
- 12 uses database CDC-enabled metadata and session evidence; no dependency on msdb.dbo.cdc_jobs. Potential CDC sessions remain REVIEW; blocking warnings are preserved.
- 18 and 24–26 take two file DMV snapshots 30 seconds apart using a session-local table variable. Current warning: >30 ms with >=10 operations in that direction. High historical latency with insufficient current activity remains REVIEW. Invalid samples remain REVIEW. Short samples are not evidence of sustained latency; repeat under workload. Snapshot file churn can limit coverage. No workload is generated.
- 24–26 retain the 15 checks and output schemas. Run one report at a time; each now includes a 30-second WAITFOR. Do not run all three routinely.
- Revision 3 is statically reviewed, not SQL Server runtime validated. The prior pilot results do not validate the new code.

## Production Safety

- Read-only diagnostics, session-local temporary tables in 24–26; scripts 07, 15 and 18 use table variables for log metadata, log size validation and I/O sampling, no application table scans or remediation.
- Dedicated connections; lock timeout 5 seconds and low deadlock priority do not bound total query duration.
- SQL Server 2019 VIEW SERVER STATE; SQL Server 2022 appropriate VIEW SERVER PERFORMANCE STATE / VIEW SERVER SECURITY STATE, msdb job visibility and error-log access as applicable. Verify permissions; do not grant sysadmin just for monitoring.
- Deadlock ring buffer is limited retention. Error log reads only current log after a 50 MB size check (file can grow after check); severity text requires review; script 15 searches the entire current log (not a 24-hour filter) and is for single-instance execution only. Run these separately, not as routine multi-server queries until tested.

## Limitations

Daily scripts cover 01–05, 07–12, 14, 18, 27 and 39 only. Other scripts are independent. Backup history is local msdb only; reconcile PPDM and other AG replicas; initial 8-day full/2-hour log thresholds are examples, not policy. CPU ring-buffer estimates and scheduler snapshots are not sustained averages. I/O reports include both current interval measurements and cumulative history; plan-cache totals are cumulative. Disk scope is SQL file volumes. Job history is visibility/retention dependent. Data allocation is not internal free space. Historical growth, recent query deltas, full 24-hour deadlock/error history, HTML and central integration remain pending.

## Validation Status

Revision 2: direct diagnostic queries for 01–14 and 16–23, guarded log read for 15, corrected conversions in 24–26. Static source review and archive verification only. SQL compilation, runtime, overhead, permission checks and production approval remain pending. See [Validation Checklist](Validation-Checklist.md).

Part of the SQL Server Production Optimization Framework.

## Production validation reminder

This troubleshooting guide covers Revision 4. Thresholds are implementation defaults, not universal SLAs. Validate against the organization's backup and capacity policies. SQL runtime validation and production approval remain required; do not execute remediation commands across Registered Servers groups.

## Revision 2 notes (historical; superseded where Revision 3 differs)

- Individual queries do not use CREATE TABLE. 07 uses read-only DBCC SQLPERF(LOGSPACE); see 03 for log reuse waits. 15 uses a table variable (tempdb-backed) for log inventory. 24–26 retain temporary staging for per-check failure isolation.
- Run in a dedicated monitoring connection; individual queries report native errors. Empty result sets are not proof of health.
- The daily scripts retain the original 13-check coverage (historical) and example thresholds. AG backups always require cross-replica/PPDM reconciliation.
- CPU ring-buffer values are best-effort and not a supported performance SLA.
- Do not run all groups until standalone and AG UAT validation succeeds.

## Maintenance coverage extension (Check ID 39)

Run 26 → 25 → 39 on affected servers. The summary now returns 20 categories. Script 39 reports index/statistics/integrity/history cleanup/error-log cycling candidate counts, enabled schedules, recent successful job outcomes and per-database last good CHECKDB evidence. Example age limits are 8 days for index/statistics/integrity and 35 days for cleanup/log cycling; adjust to approved policy in all four scripts.

Job-step matching is heuristic: custom wrappers, SSIS maintenance plans, external schedules, Ola parameters, AG role gating, job history retention and permissions can hide or misrepresent actual coverage. INFO is evidence only, not proof of coverage. REVIEW requires verification, not automatic job creation. An enabled schedule is not proof of a recurring valid schedule or successful execution. Index/statistics maintenance requirements depend on workload and policy; automatic statistics updates may suffice. CHECKDB evidence on AG databases reflects the primary; verify offloaded secondary checks separately. Backup coverage remains Check ID 08 / Script 38; PPDM catalog verification is required. SQL Agent service status is Check ID 02. SQL Server runtime validation pending.

| Script | Purpose | Frequency |
|---|---|---|
| [39-Maintenance-Coverage-Assessment.sql](39-Maintenance-Coverage-Assessment.sql) | Maintenance coverage evidence | On demand (Check ID 39) |

## Release extension: scripts 40–54

Daily reports now cover 20 categories. The other additions are on demand; 46 and 47 require an explicit database parameter. Query Store scans eligible primary/standalone database metadata only; error-log assessment enumerates file metadata without reading log contents. Thresholds are examples, not automatic remediation.

| Script | Purpose |
|---|---|
| [40-Database-Corruption-Assessment.sql](40-Database-Corruption-Assessment.sql) | Database Corruption Assessment |
| [41-Database-File-Growth-Assessment.sql](41-Database-File-Growth-Assessment.sql) | Database File Growth Assessment |
| [42-SQL-Error-Log-Assessment.sql](42-SQL-Error-Log-Assessment.sql) | SQL Error Log Assessment |
| [43-SQL-Agent-Alert-Assessment.sql](43-SQL-Agent-Alert-Assessment.sql) | SQL Agent Alert Assessment |
| [44-Database-Recovery-Readiness.sql](44-Database-Recovery-Readiness.sql) | Database Recovery Readiness |
| [45-Database-Configuration-Assessment.sql](45-Database-Configuration-Assessment.sql) | Database Configuration Assessment |
| [46-Statistics-Health-Assessment.sql](46-Statistics-Health-Assessment.sql) | Statistics Health Assessment |
| [47-Index-Health-Assessment.sql](47-Index-Health-Assessment.sql) | Index Health Assessment |
| [48-Query-Store-Assessment.sql](48-Query-Store-Assessment.sql) | Query Store Assessment |
| [49-Connection-and-Session-Assessment.sql](49-Connection-and-Session-Assessment.sql) | Connection and Session Assessment |
| [50-AG-Failover-Readiness.sql](50-AG-Failover-Readiness.sql) | AG Failover Readiness |
| [51-SQL-Server-Security-Assessment.sql](51-SQL-Server-Security-Assessment.sql) | SQL Server Security Assessment |
| [52-SQL-Server-Patch-Compliance.sql](52-SQL-Server-Patch-Compliance.sql) | SQL Server Patch Compliance |
| [53-Scheduled-Job-Duration-Assessment.sql](53-Scheduled-Job-Duration-Assessment.sql) | Scheduled Job Duration Assessment |
| [54-Resource-Capacity-Assessment.sql](54-Resource-Capacity-Assessment.sql) | Resource Capacity Assessment |

Script 47 does not identify duplicate definitions; Script 51 does not assess orphaned users; Script 52 returns build evidence, not a verified current compliance verdict. Script 44 does not prove backup chain or restore readiness. Script 53 uses an example duration threshold, not a historical baseline.
