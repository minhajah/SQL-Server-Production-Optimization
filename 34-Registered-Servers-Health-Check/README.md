# Module 34 – Registered Servers Health Check


## Current security and worker-pressure update

Daily IDs 67 and 70 are added to 24–26 and 55. Existing 105 SQL columns, 106 with SSMS prefix, and column order remain unchanged. New findings use Item/Finding; dedicated typed fields are not added. Update Excel Check ID Reference and any hardcoded coverage counts or ID filters to 22 before switching Script 55; validate formulas in Office 2016.

| ID | Diagnostic | Frequency / action |
|---|---|---|
| 67 | [TDE status](67-TDE-Status-Assessment.sql) | Daily via 55; REVIEW unencrypted, transitional or unknown; compare approved exceptions. |
| 68 | [Orphaned users](68-Orphaned-Users-Assessment.sql) | Weekly and after restore/failover; SQL instance-mapped users only; verify SID metadata and AG replicas. |
| 69 | [TDE certificate](69-TDE-Certificate-Assessment.sql) | Weekly on each replica; check expiry, private-key evidence and recoverability; no automatic rotation. |
| 70 | [Worker thread pressure](70-Worker-Thread-Pressure.sql) | Daily via 55; WARNING current THREADPOOL waits or queued worker tasks; repeat and investigate blockers, workload and parallelism. |

No persistent objects or remediation. Missing/hidden databases and principals require coverage reconciliation. TDE expiry alone does not stop existing encryption; local export evidence is not proof of restoreability. Worker counts from visible schedulers are not total worker utilization. Daily snapshots do not capture all transient waits.

References: [Microsoft TDE](https://learn.microsoft.com/en-us/sql/relational-databases/security/encryption/transparent-data-encryption), [orphaned users](https://learn.microsoft.com/en-us/sql/sql-server/failover-clusters/troubleshoot-orphaned-users-sql-server), [scheduler DMV](https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-views/sys-dm-os-schedulers-transact-sql), [certificate metadata](https://learn.microsoft.com/en-us/sql/relational-databases/system-catalog-views/sys-certificates-transact-sql). Original SQL; no external code imported.

Remaining: bounded recent SQL errors, reliable daily deadlock evidence, TempDB thresholds, restart comparison, sleeping blocker coverage and centralized monitoring integration.

## Overview

Optional manual SSMS monitoring extension to the original 33-module roadmap. SQL Server 2019/2022 on Windows; standalone and Always On validation pending. Routine SQL collection is designed without persistent objects or configuration changes; some diagnostics use session-local staging. Script 65 is an active trace exception. Use dedicated monitoring connections.

## Daily Excel workflow and Always On triage (AG revision)

Run [55-Daily-Health-Export.sql](55-Daily-Health-Export.sql) once across the accessible registered group, export CSV with headers, and import into DBA Priorities. The 105 SQL columns (106 including the SSMS server-name column), 22 Check IDs (67 and 70 added) and unchanged `55-v2.0` column schema identifier. Check ID 04 appends diagnostic evidence to Finding without shifting any columns. Verify expected server coverage first. Use the Always On Analysis worksheet to group observations by AG, target replica and issue. It does not replace the raw database-level evidence. Multiple observations may describe the same database. Never treat a historical error or one snapshot as proof of an ongoing network incident.

| Evidence | Next investigation |
|---|---|
| Replica disconnected / not synchronizing | [04](04-Always-On-Health.sql), [28](28-Always-On-Endpoint-Diagnostics.sql), [66](66-AG-Connection-Error-History.sql); test both directions with [58](58-AG-Endpoint-Connectivity.ps1) |
| Suspended / database state | [30](30-AG-Synchronization-Diagnostics.sql), [15](15-Critical-SQL-Server-Errors.sql); verify cause before approved resume |
| Send queue | [30](30-AG-Synchronization-Diagnostics.sql), [56](56-AG-Transport-Performance-Diagnostics.sql); compare rates and multiple samples |
| Redo queue | [30](30-AG-Synchronization-Diagnostics.sql), [56](56-AG-Transport-Performance-Diagnostics.sql), [33](33-Storage-Performance-Diagnostics.sql) |
| Uncertain / resolving | [28](28-Always-On-Endpoint-Diagnostics.sql), [29](29-Cluster-Quorum-Assessment.sql), recheck from both replicas |
| Recurring connectivity failures | [57](57-Always-On-Health-XE-Analysis.sql), [59](59-DNS-Resolution-Diagnostics.ps1), [60](60-Windows-Firewall-Diagnostics.ps1), [61](61-TCP-Port-Process-Diagnostics.ps1), [62](62-Network-Adapter-Diagnostics.ps1), [63](63-Network-Routing-Diagnostics.ps1), [64](64-Cluster-Network-Diagnostics.ps1) |
| Packet capture (approval only) | [65](65-Network-Packet-Capture.ps1) starts a trace and writes files; not routine read-only monitoring. |

Healthy asynchronous SYNCHRONIZING is normal. Real NOT SYNCHRONIZING, suspension and DISCONNECTED remain critical. A single sample cannot establish duration. Queue estimates are approximate seconds at the reported rate, not guaranteed catch-up times; zero or missing rate means unavailable. Error timestamp is server-local and may be historical. Do not restart, remove an AG database, resume blindly or fail over based on one export. SQL diagnostics 56, 57 and 66 and PowerShell 58–65 are on demand (58 may also be used for targeted daily critical-AG connectivity review); run network tests at both endpoint hosts. Missing remote DMV rows on a secondary do not alone prove disconnection.

## Quick Start – Daily Monitoring Workflow

**Active alerts → Script 55 → Excel import and coverage → DBA Priorities → targeted diagnostics → approved action → verification.** Script 55 is the default daily entry point. Do not run all 70 scripts routinely. An active incident takes precedence over the daily collection.

| Step | Script / action | When to use |
|---:|---|---|
| 1 | Existing monitoring alerts | Review active alerts; investigate urgent incidents immediately. |
| 2 | [55-Daily-Health-Export.sql](55-Daily-Health-Export.sql) | Once across each accessible production registered-server group. Save merged CSV with headers and server-name column. |
| 3 | Master DBA Priorities workbook | Preserve yesterday's snapshot, import today's export once, validate mappings, helper formulas and coverage. |
| 4 | DBA Priorities / Daily Changes / Always On Analysis | Prioritize critical and collection-error findings, then warnings and reviews. Group duplicate AG observations without suppressing individual evidence. |
| 5 | Relevant individual diagnostic | Run only on affected instance(s); use the Check ID matrix and AG runbook. |
| 6 | Approved corrective action and verification | Rerun relevant diagnostics and confirm service recovery; retain unresolved items for escalation. |

### Alternative SQL-only workflow (if Excel is unavailable)

Run [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql), then [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql) on affected instances; use [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) if full evidence is needed. These reports collect independently; they are not mandatory after Script 55. Avoid repeating the same collection unnecessarily.

### How to read the summary (Script 26)

| Column | Meaning |
|---|---|
| Checks_Returned | Distinct monitoring categories returned; expected 22, not 22 passed checks. |
| Errors | Number of collection error findings. |
| Critical_Findings | Number of critical findings. |
| Warnings | Number of warning findings. |
| Review_Findings | Number of findings requiring verification. |
| Status | Overall status: CRITICAL > ERROR > WARNING > REVIEW > NO FLAGGED FINDINGS. |

**NO FLAGGED FINDINGS:** No routine follow-up is required for the covered checks if all intended instances responded and coverage is verified. This is not a guarantee of overall health. Missing servers, missing categories and collection errors require investigation.

**Example:** `22 | 0 | 0 | 26 | 1 | WARNING` means 22 categories returned, zero collection errors, zero critical findings, 26 warnings and one review finding. Run Script 25; if it returns Check_ID 07, 08, 12 and 18, run only the corresponding four diagnostic scripts from the table below. Counts are findings, not necessarily unique issues.


## Master Excel workbook (Office Professional Plus 2016)

Use one local master workbook, currently V6, rather than separate workbooks. The 14 worksheets support a single current import. The workbook contains private production data; do not publish or upload it for external troubleshooting.

| Worksheet | Maintenance / use |
|---|---|
| Raw Data | Daily: replace prior CSV values only; retain headers and helper formulas. |
| Previous Data | Daily: retain prior snapshot values in A:G; preserve H:I helper formulas and table coverage. |
| Server Mapping | Register actual Server_Name (Raw Data column B), category and expected status. Verify received rows and coverage daily. |
| DBA Priorities | Daily flagged findings, recommended diagnostics. |
| Daily Changes | New, recurring and changed findings; absence is not proof of resolution. |
| Always On Analysis | Group AG findings; validate helper status before interpreting a blank display. |
| Production Improvements | Weekly preventive review. |
| Troubleshooting Summary | Sanitized aggregate counts. |
| Troubleshooting Details | Detailed anonymized technical evidence; export reviewed values only. |
| Private Server Mapping | Permanent anonymous server/replica IDs; update for new entries only. |
| Private Database Mapping | Permanent database/object references; update for new entries only. |
| Private AG Mapping | Permanent AG references; update for new entries only. |
| Check ID Reference | Daily Check IDs and diagnostic script guidance. |
| Instructions | Local import and workbook usage guidance. |

### Daily import validation

- Keep yesterday's snapshot before replacing Raw Data; archive source CSVs internally by date and group.
- Import the 106 CSV columns into A:DB starting at the actual first data row immediately below the workbook headers. Do not paste over DC:DJ. Resize RawExport through DJ to include all current rows, remove stale records, and extend helper formulas from the actual first data row. Resize PreviousExport and extend its helpers as needed.
- Confirm numeric/text Check IDs resolve, categories map against the actual Server_Name, and all expected servers and categories returned. Private mapping is separate from business-category mapping. Do not reassign or recycle anonymous IDs.
- If Always On Analysis shows `FILL AG HELPER`, verify DI (AG_Flag_Running) and DJ (AG_Group_Key) and table coverage. For contiguous data, the running count must equal the flagged AG observation count within the current table. Example if the first data row is 4: `=IF(B4="","",N(DI3)+--AND(IFERROR(--D4,-1)=4,OR(E4="CRITICAL",E4="ERROR",E4="WARNING",E4="REVIEW")))`. Adjust row references to the actual layout. Recalculate with Ctrl+Alt+F9. Do not interpret a blocked or incomplete report as healthy.
- If a lookup shows Unknown Check ID or Unmapped, verify column positions, actual worksheet lookup ranges, server-name match and numeric/text ID formatting. Do not overwrite formula columns with manual category values.

### Confidential troubleshooting

Use Troubleshooting Details to select the affected Check ID; include healthy context when needed (e.g. all Check ID 04 observations). Preserve permanent SRV/DB/AG IDs so recommendations can be mapped locally. Exclude names, IPs, listener details, accounts, raw messages, SQL text and other confidential fields. Copy reviewed cells as **values only** into a fresh blank workbook, inspect every value and verify organizational approval before sharing. Never share the full master, raw data, previous data or private mappings. Unknown/unmapped references require local registration before reliable correlation. Anonymous identifiers alone do not guarantee confidentiality.

V6 formula fixes were supplied, but actual Office 2016 recalculation and the reported AG helper issue remain to be verified in the user's local workbook. Do not claim a fully validated workbook release.

## Monitoring frequency and planned enhancements

| Frequency | Scope |
|---|---|
| Daily | Alert review, Script 55, coverage, DBA Priorities, Daily Changes and AG analysis where applicable. |
| Daily targeted, critical AGs | Script 58 from actual replica hosts; listener connectivity and endpoint health where access and policy permit. This is a separate manual check, not part of the current CSV. |
| Weekly / policy-based | Maintenance, quorum/readiness, security/TDE, patch and reboot evidence, DNS/PTR, capacity and backup recovery readiness. Use relevant existing diagnostics; verify with Infra and backup tools. |
| On demand | Root-cause SQL and network diagnostics; packet capture only with approval. |
| Continuous | Existing SQL Agent alerts where configured; a daily snapshot cannot detect every transient incident. |

The following are **proposed enhancements**, not confirmed additions to Script 55: bounded recent critical SQL errors, HADR endpoint/connection history and failover readiness, quorum/witness checks, replication lag/RPO/RTO evidence, deadlock history, service-restart detection, and a lightweight separate network/listener assessment. Pending reboot, DNS/PTR, certificate expiry, patch compliance, SPN and TDE reviews should be assessed against policy. Reuse existing diagnostics where possible; update the export dictionary and Excel formulas only if the export contract changes. Other proposed additions are not implemented in this update.

Proposed Script 28 enhancement: complete endpoint inventory including Service Broker. Proposed Script 66 enhancement: explicit 35204 and stopped/disabled endpoint messages. These changes were discussed but are not present in the supplied AG patch and are not represented as implemented.

## Check ID Reference and DBA Troubleshooting

Use this guide primarily with [55-Daily-Health-Export.sql](55-Daily-Health-Export.sql), or with [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) and [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql). `Check_ID` identifies the monitoring category, not a native SQL Server error number. `Item` identifies the affected database, file, session or component; `Finding` provides the evidence. The consolidated reports cover 22 categories. Multiple findings can belong to one category.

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

After the basic Check ID script, use these follow-ups if the cause remains unclear. Scripts 28–38 are on-demand diagnostics, not new daily Check IDs. Scripts 56–66 extend this diagnostic library; see the complete index. Execute separately on the affected instance(s), not on a multi-server group. Verify permissions, capture timestamps and repeat samples where needed. Do not publish internal results.

| Check ID | Follow-up SQL script | Investigation / next action |
|---|---|---|
| 04 | [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) | Check SQL endpoint state, port and error evidence; use Script 58 for actual bidirectional TCP tests. |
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

1. Verify the DATABASE_MIRRORING endpoint exists, is STARTED, and note the actual configured port and each replica endpoint URL. A stopped SERVICE_BROKER endpoint is not by itself an Always On fault; do not enable it solely for AG troubleshooting. Compare last connection error timestamps with the incident time.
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

5. On both hosts, test localhost and the host’s own intended endpoint IP using `Test-NetConnection` with the actual port. Confirm the listening PID belongs to the expected SQL instance and the bind address is correct. Ping failure alone is not proof of TCP failure. On the destination host of a failed connection, inspect firewall profiles and explicit local-port rules (read-only, elevated access may be required):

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
| Both directions fail | Verify local/own-IP TCP and SQL listener ownership first; if local tests pass, investigate Windows firewall, network ACLs, routing, VLANs and endpoint security with Infra. |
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

1. Confirm every expected instance responded and all 22 distinct daily Check IDs returned. Collection errors or missing checks are not passed checks.
2. Review DBA Priorities and Daily Changes. Prioritize critical findings and collection failures, then warnings and review items. A missing issue is not resolved unless collection coverage is confirmed.
3. Use Always On Analysis for replica-level grouping; retain original database observations. Use the individual diagnostic matrix to select the next script.
4. Use 24–26 only when additional SQL-only reports are needed; each collects independently, including its own I/O sample.
5. Keep timestamps, evidence, actual identifiers and remediation records internally. Share only reviewed, values-only anonymized troubleshooting evidence when permitted.
6. After approved action, repeat relevant checks, verify progress and escalate unresolved findings.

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

Register physical SQL instances in SSMS (Ctrl+Alt+G). Group by environment/site and access; retain production subgroups Normal Server, Critical Servers, Very Critical Servers and Standalone if useful. Standalone describes architecture, not business criticality. Keep inaccessible DR in a separately accessible group; verify DR coverage separately. Right-click the parent group > New Query, enable merged results and Add server name to results. Test with a UAT instance first. Run Script 55 once per accessible group, export CSV with headers and verify the expected instance list. Do not run multi-result diagnostics across a large registered group.

## Scripts – complete index (01–70)

Daily Check ID rows are collected through Script 55; their individual scripts are for focused follow-up. 24–26 are optional alternative reports. PowerShell scripts execute on authorized Windows hosts, not through SQL Server. Script 65 is approval-only and writes trace files.

| Script | Description | Execution frequency |
|---|---|---|
| [01-Server-Connectivity.sql](01-Server-Connectivity.sql) | Server Connectivity | Daily via 55; individual on demand |
| [02-SQL-Service-Status.sql](02-SQL-Service-Status.sql) | SQL Service Status | Daily via 55; individual on demand |
| [03-Database-Status.sql](03-Database-Status.sql) | Database Status | Daily via 55; individual on demand |
| [04-Always-On-Health.sql](04-Always-On-Health.sql) | Always On Health | Daily via 55; individual on demand |
| [05-Disk-Space.sql](05-Disk-Space.sql) | Disk Space | Daily via 55; individual on demand |
| [06-Database-File-Allocation.sql](06-Database-File-Allocation.sql) | Database File Allocation | On demand |
| [07-Transaction-Log-Utilization.sql](07-Transaction-Log-Utilization.sql) | Transaction Log Utilization | Daily via 55; individual on demand |
| [08-Backup-Status.sql](08-Backup-Status.sql) | Backup Status | Daily via 55; individual on demand |
| [09-SQL-Agent-Job-Failures.sql](09-SQL-Agent-Job-Failures.sql) | SQL Agent Job Failures | Daily via 55; individual on demand |
| [10-CPU-Scheduler-Pressure.sql](10-CPU-Scheduler-Pressure.sql) | CPU Scheduler Pressure | Daily via 55; individual on demand |
| [11-Memory-Pressure.sql](11-Memory-Pressure.sql) | Memory Pressure | Daily via 55; individual on demand |
| [12-Blocking-Long-Running-Queries.sql](12-Blocking-Long-Running-Queries.sql) | Blocking Long Running Queries | Daily via 55; individual on demand |
| [13-Deadlock-History.sql](13-Deadlock-History.sql) | Deadlock History | On demand |
| [14-TempDB-Utilization.sql](14-TempDB-Utilization.sql) | TempDB Utilization | Daily via 55; individual on demand |
| [15-Critical-SQL-Server-Errors.sql](15-Critical-SQL-Server-Errors.sql) | Critical SQL Server Errors | On demand |
| [16-High-Resource-Queries.sql](16-High-Resource-Queries.sql) | High Resource Queries | On demand |
| [17-Wait-Statistics.sql](17-Wait-Statistics.sql) | Wait Statistics | On demand |
| [18-IO-Latency.sql](18-IO-Latency.sql) | IO Latency | Daily via 55; individual on demand |
| [19-Database-Growth-Baseline.sql](19-Database-Growth-Baseline.sql) | Database Growth Baseline | On demand |
| [20-Maintenance-Job-Status.sql](20-Maintenance-Job-Status.sql) | Maintenance Job Status | On demand |
| [21-Integrity-Check-Status.sql](21-Integrity-Check-Status.sql) | Integrity Check Status | On demand |
| [22-Configuration-Review.sql](22-Configuration-Review.sql) | Configuration Review | On demand |
| [23-Security-Review.sql](23-Security-Review.sql) | Security Review | On demand |
| [24-Daily-Health-Check.sql](24-Daily-Health-Check.sql) | Daily Health Check | Alternative SQL-only report |
| [25-Daily-Exception-Report.sql](25-Daily-Exception-Report.sql) | Daily Exception Report | Alternative SQL-only report |
| [26-Server-Health-Summary.sql](26-Server-Health-Summary.sql) | Server Health Summary | Alternative SQL-only report |
| [27-OS-Uptime-Assessment.sql](27-OS-Uptime-Assessment.sql) | OS Uptime Assessment | Daily via 55; individual on demand |
| [28-Always-On-Endpoint-Diagnostics.sql](28-Always-On-Endpoint-Diagnostics.sql) | Always On Endpoint Diagnostics | On demand |
| [29-Cluster-Quorum-Assessment.sql](29-Cluster-Quorum-Assessment.sql) | Cluster Quorum Assessment | On demand |
| [30-AG-Synchronization-Diagnostics.sql](30-AG-Synchronization-Diagnostics.sql) | AG Synchronization Diagnostics | On demand |
| [31-CPU-Root-Cause-Analysis.sql](31-CPU-Root-Cause-Analysis.sql) | CPU Root Cause Analysis | On demand |
| [32-Memory-Root-Cause-Analysis.sql](32-Memory-Root-Cause-Analysis.sql) | Memory Root Cause Analysis | On demand |
| [33-Storage-Performance-Diagnostics.sql](33-Storage-Performance-Diagnostics.sql) | Storage Performance Diagnostics | On demand |
| [34-TempDB-Diagnostics.sql](34-TempDB-Diagnostics.sql) | TempDB Diagnostics | On demand |
| [35-Transaction-Log-Diagnostics.sql](35-Transaction-Log-Diagnostics.sql) | Transaction Log Diagnostics | On demand |
| [36-Blocking-Root-Cause-Analysis.sql](36-Blocking-Root-Cause-Analysis.sql) | Blocking Root Cause Analysis | On demand |
| [37-Query-Performance-Diagnostics.sql](37-Query-Performance-Diagnostics.sql) | Query Performance Diagnostics | On demand |
| [38-Backup-Failure-Diagnostics.sql](38-Backup-Failure-Diagnostics.sql) | Backup Failure Diagnostics | On demand |
| [39-Maintenance-Coverage-Assessment.sql](39-Maintenance-Coverage-Assessment.sql) | Maintenance Coverage Assessment | Daily via 55; individual on demand |
| [40-Database-Corruption-Assessment.sql](40-Database-Corruption-Assessment.sql) | Database Corruption Assessment | Daily via 55; individual on demand |
| [41-Database-File-Growth-Assessment.sql](41-Database-File-Growth-Assessment.sql) | Database File Growth Assessment | Daily via 55; individual on demand |
| [42-SQL-Error-Log-Assessment.sql](42-SQL-Error-Log-Assessment.sql) | SQL Error Log Assessment | Daily via 55; individual on demand |
| [43-SQL-Agent-Alert-Assessment.sql](43-SQL-Agent-Alert-Assessment.sql) | SQL Agent Alert Assessment | On demand; optional scheduled-policy review |
| [44-Database-Recovery-Readiness.sql](44-Database-Recovery-Readiness.sql) | Database Recovery Readiness | On demand; optional scheduled-policy review |
| [45-Database-Configuration-Assessment.sql](45-Database-Configuration-Assessment.sql) | Database Configuration Assessment | On demand; optional scheduled-policy review |
| [46-Statistics-Health-Assessment.sql](46-Statistics-Health-Assessment.sql) | Statistics Health Assessment | On demand; optional scheduled-policy review |
| [47-Index-Health-Assessment.sql](47-Index-Health-Assessment.sql) | Index Health Assessment | On demand; optional scheduled-policy review |
| [48-Query-Store-Assessment.sql](48-Query-Store-Assessment.sql) | Query Store Assessment | Daily via 55; individual on demand |
| [49-Connection-and-Session-Assessment.sql](49-Connection-and-Session-Assessment.sql) | Connection and Session Assessment | On demand |
| [50-AG-Failover-Readiness.sql](50-AG-Failover-Readiness.sql) | AG Failover Readiness | On demand; optional scheduled-policy review |
| [51-SQL-Server-Security-Assessment.sql](51-SQL-Server-Security-Assessment.sql) | SQL Server Security Assessment | On demand; optional scheduled-policy review |
| [52-SQL-Server-Patch-Compliance.sql](52-SQL-Server-Patch-Compliance.sql) | SQL Server Patch Compliance | On demand; optional scheduled-policy review |
| [53-Scheduled-Job-Duration-Assessment.sql](53-Scheduled-Job-Duration-Assessment.sql) | Scheduled Job Duration Assessment | Daily via 55; individual on demand |
| [54-Resource-Capacity-Assessment.sql](54-Resource-Capacity-Assessment.sql) | Resource Capacity Assessment | On demand; optional scheduled-policy review |
| [55-Daily-Health-Export.sql](55-Daily-Health-Export.sql) | Daily Health Export | Primary daily export |
| [56-AG-Transport-Performance-Diagnostics.sql](56-AG-Transport-Performance-Diagnostics.sql) | AG Transport Performance Diagnostics | On demand |
| [57-Always-On-Health-XE-Analysis.sql](57-Always-On-Health-XE-Analysis.sql) | Always On Health XE Analysis | On demand |
| [58-AG-Endpoint-Connectivity.ps1](58-AG-Endpoint-Connectivity.ps1) | AG Endpoint Connectivity | On demand; targeted critical AG connectivity review |
| [59-DNS-Resolution-Diagnostics.ps1](59-DNS-Resolution-Diagnostics.ps1) | DNS Resolution Diagnostics | On demand; optional scheduled-policy review |
| [60-Windows-Firewall-Diagnostics.ps1](60-Windows-Firewall-Diagnostics.ps1) | Windows Firewall Diagnostics | On demand |
| [61-TCP-Port-Process-Diagnostics.ps1](61-TCP-Port-Process-Diagnostics.ps1) | TCP Port Process Diagnostics | On demand |
| [62-Network-Adapter-Diagnostics.ps1](62-Network-Adapter-Diagnostics.ps1) | Network Adapter Diagnostics | On demand |
| [63-Network-Routing-Diagnostics.ps1](63-Network-Routing-Diagnostics.ps1) | Network Routing Diagnostics | On demand |
| [64-Cluster-Network-Diagnostics.ps1](64-Cluster-Network-Diagnostics.ps1) | Cluster Network Diagnostics | On demand |
| [65-Network-Packet-Capture.ps1](65-Network-Packet-Capture.ps1) | Network Packet Capture | Approval only; active trace |
| [66-AG-Connection-Error-History.sql](66-AG-Connection-Error-History.sql) | AG Connection Error History | On demand |

## Collection Output

Individual checks now use typed, metric-specific columns. Enable SSMS Add server name to results, especially for 07 (native DBCC output) and 15 (native procedure output). Scripts 24–25 retain Server_Name, Capture_Time_UTC, Check_ID, Status, Item, Finding. Script 26 returns a separate single-row summary; 25 may return no rows when no flags exist. This is not the central collector or assessment contract; an adapter would be required for integration. INFO is observational, REVIEW is incomplete coverage/context, and ERROR is collection failure. No flags do not certify health.

## Historical revision notes – advanced diagnostics extension (Scripts 29–38)

- Ten on-demand SQL scripts added; no changes to existing SQL files or the 20 daily checks.
- Script 33 uses a 30-second interval and a session-local table variable. Other new scripts do not explicitly create tables.
- SQL Server runtime validation, permissions and overhead verification remain pending. Script 37 ranks cached statements and may be moderately expensive on large plan caches; use only when needed.

## Historical Revision 4 follow-up – Always On incident diagnostics

- Added Script 28 and the Check ID 04 network investigation runbook. At that historical revision, daily reports and then-current 14-check coverage were unchanged. Windows commands are manual, read-only and run on replica hosts; no PowerShell dependency for daily monitoring. Script 28 has multiple result sets and requires individual execution and UAT validation.

## Historical Revision 4 – OS uptime and monthly patching review

- Script 01 adds estimated Windows boot time (UTC), Windows uptime and SQL uptime. Script 27 provides dedicated diagnosis; both use direct SELECT without temporary tables.
- Scripts 24–26 now include Check ID 27; expect 15 distinct categories. Summary columns remain unchanged. INFO findings are visible in 24 or 27, not in the exception report or summary flag counts.
- Default thresholds: INFO 35 days, WARNING 45 days, CRITICAL 90 days. Edit the three @RSUptime...Days variables consistently in 24–27 if policy changes. Thresholds are internal maintenance-review defaults, not vendor requirements or proof of service impact.
- Windows uptime uses ms_ticks; estimated boot UTC uses current UTC minus elapsed ticks. SQL uptime uses the difference between ms_ticks and sqlserver_start_time_ms_ticks. Confirm actual pending reboot and patch compliance through the OS/Infrastructure team; the scripts do not read registry or restart anything.
- Prior CDC and NULL aggregate fixes are retained. For two-node clusters, verify quorum and witness before any approved shutdown; validate secondary health and synchronization before planned failover.
- Revision 4 is not runtime validated. Test 01, 27 and 24–26 with actual monitoring credentials on UAT before production rollout.

## Historical Revision 3 – production pilot feedback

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

Current consolidated daily coverage is 01–05, 07–12, 14, 18, 27, 39–42, 48, 53, 67 and 70 (22 Check IDs). Other scripts are independent. Backup history is local msdb only; reconcile PPDM and other AG replicas; initial 8-day full/2-hour log thresholds are examples, not policy. CPU ring-buffer estimates and scheduler snapshots are not sustained averages. I/O reports include both current interval measurements and cumulative history; plan-cache totals are cumulative. Disk scope is SQL file volumes. Job history is visibility/retention dependent. Data allocation is not internal free space. Historical growth, recent query deltas, full 24-hour deadlock/error history, HTML and central integration remain pending.

## Validation Status

Current documentation is reconciled against the supplied repository archive and AG update patch, not a live GitHub deployment. All 70 script links use the intended post-patch filenames; remove obsolete duplicate 55/history and extensionless files only after applying the patch. SQL runtime, permissions, performance and actual Excel 2016 recalculation remain unverified. Script 66 defaults to seven days, current log plus two archives, skipping logs larger than 256 MB; historical matches are not proof of a current fault and skipped logs limit coverage.

Historical Revision 2: direct diagnostic queries for 01–14 and 16–23, guarded log read for 15, corrected conversions in 24–26. Static source review and archive verification only. SQL compilation, runtime, overhead, permission checks and production approval remain pending. See [Validation Checklist](Validation-Checklist.md).

Part of the SQL Server Production Optimization Framework.

## Production validation reminder

This guide covers the Script 55 AG revision and diagnostic index through 70; historical revisions below describe earlier coverage, not the current daily scope. Thresholds are implementation defaults, not universal SLAs. Validate against the organization's backup and capacity policies. SQL runtime validation and production approval remain required; do not execute remediation commands across Registered Servers groups.

## Revision 2 notes (historical; superseded where Revision 3 differs)

- Individual queries do not use CREATE TABLE. 07 uses read-only DBCC SQLPERF(LOGSPACE); see 03 for log reuse waits. 15 uses a table variable (tempdb-backed) for log inventory. 24–26 retain temporary staging for per-check failure isolation.
- Run in a dedicated monitoring connection; individual queries report native errors. Empty result sets are not proof of health.
- The daily scripts retain the original 13-check coverage (historical) and example thresholds. AG backups always require cross-replica/PPDM reconciliation.
- CPU ring-buffer values are best-effort and not a supported performance SLA.
- Do not run all groups until standalone and AG UAT validation succeeds.

## Maintenance coverage extension (Check ID 39)

Use Script 55 → DBA Priorities → 39 on affected servers (or 26 → 25 → 39 in SQL-only mode). The summary now returns 20 categories. Script 39 reports index/statistics/integrity/history cleanup/error-log cycling candidate counts, enabled schedules, recent successful job outcomes and per-database last good CHECKDB evidence. Example age limits are 8 days for index/statistics/integrity and 35 days for cleanup/log cycling; adjust to approved policy in all four scripts.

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
