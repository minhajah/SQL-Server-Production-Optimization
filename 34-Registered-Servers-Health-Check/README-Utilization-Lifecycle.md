# Module 34 – SQL Server Utilization & Lifecycle Management

Add the seven numbered scripts directly to `34-Registered-Servers-Health-Check/` in SQL-Server-Production-Optimization. This is an additive package; do not replace the main README, Script 55, export dictionary or Excel workbook. Merge the accompanying README section manually. Numbering 81–87 was checked against the available local repository snapshot (through 66) and security/worker update (67–70); verify the live branch before uploading. Numbers 71–80 remain reserved for proposed diagnostics.

## Scope and safety

SQL Server on Windows, target SQL Server 2016–2022; SQL scripts are standalone SSMS queries with one result set each. No persistent objects, user-table scans, configuration changes, jobs, service control, or automatic remediation. Use the approved DBA account, initially on one noncritical instance, then registered server groups. SQL metadata and DMVs require sufficient visibility (VIEW SERVER STATE on older versions; applicable VIEW SERVER PERFORMANCE STATE / VIEW SERVER SECURITY STATE on newer versions, plus database metadata and msdb permissions). Prefer an authorized DBA account for this audit; restricted accounts can silently see fewer rows. Do not grant permissions automatically. Any failed query or incomplete visibility is UNKNOWN, not inactive. SSMS may prepend a server name column; retain both until identity reconciliation. No runtime SQL Server or Windows PowerShell test was available during preparation.

| Script | Frequency | Evidence |
|---|---|---|
| 81 | Weekly | Instance inventory, sessions, jobs, AG/FCI dependencies, startup |
| 82 | Daily/weekly | Per-database index activity and observation limitations |
| 83 | Daily, multiple time windows | Current session groups, client/application/login evidence |
| 84 | Weekly | Enabled jobs, enabled schedules, retained execution outcomes |
| 85 | Monthly | Windows Database Engine service discovery, running/stopped/disabled, failed host queries |
| 86 | On demand | Visible dependencies before any decommissioning proposal |
| 87 | Monthly | SQL edition, visible logical CPUs, memory, allocated files; not licensing entitlement |

## Execution sequence

1. Obtain the approved Windows VM/physical host inventory from infrastructure, including DR, stopped hosts and named instances. Run 85 against that list, locally or via authorized CIM access. Do not scan arbitrary network ranges. Reconcile host/instance names with registered servers and cluster virtual names; a stopped clustered service can be normal on a passive node.
2. Run 81 across known accessible SQL instances via SSMS Registered Servers. Save results locally as dated CSV files. Separately retain SSMS errors and the expected target list; an unreachable instance produces no SQL result.
3. Run 82 and 83 on the same scope daily, including business hours, night batch periods and month-end. Run 84 weekly. Do not treat a zero-row 83 result as a successful collection without separate execution evidence.
4. Collect 87 and infrastructure CPU, memory, disk and network utilization history. Collect 86 for candidates, then verify inbound dependencies and business ownership outside SQL.
5. Retain evidence for at least 60–90 days (longer for quarterly/annual workloads). Review with owners, infrastructure, security and licensing teams. No script establishes permission to shut down a server.

### PowerShell example

```powershell
# On the local Windows server
.\85-SQL-Installation-Discovery.ps1
# On an approved administration server; one hostname per line
.\85-SQL-Installation-Discovery.ps1 -ComputerName (Get-Content .\ApprovedHosts.txt) |
    Export-Csv .\SQL-Service-Discovery.csv -NoTypeInformation -Encoding UTF8
```

Uses Win32_Service via CIM (remote access requires authorized connectivity and rights). Reports default and named Database Engine services only, not every installed SQL feature, registry-only installations, LocalDB, containers or Linux. No engine service found does not prove SQL components are absent. For those cases ask infrastructure for software inventory and SQL Setup Installed Features Discovery Report. Do not change firewall, WinRM or execution policy to force discovery.

## Interpret the evidence

- 81: current sessions include administration, monitoring, maintenance and connection pools. Jobs may be maintenance or business; inspect ownership and schedule. No user databases does not exclude system-database or integration usage. AG count/FCI flag is dependency evidence, not a definitive role inventory.
- 82: `NULL` means no visible index evidence, not zero business usage. Index usage DMVs reset on restart and entries can disappear when a database is closed/detached or indexes change. Heap/index access, maintenance, read-only workloads and memory-optimized workloads require additional context. `user_updates` counts operations, not rows. Startup age is an upper bound on counter history, not a guarantee of continuous observation. AG membership is intentionally classified separately; correlate across replicas. Timestamp columns marked Local are server local time, not UTC.
- 83: session database is current context, not every database touched; host/program labels are client-reported and can be inaccurate. Current sessions are not historical logins. Avoid publishing actual names or login details. Short connections may be missed entirely. For stronger evidence consider existing approved application logs or a bounded, reviewed historical collector.
- 84: last run date is a YYYYMMDD integer from retained job outcome history; retention may hide older runs. Enabled schedules are not proof of execution; event-driven/manual jobs may have no schedule. Review business vs maintenance job identity locally.
- 86: outbound linked servers only; inbound links, application connection strings, reporting, ETL, external schedulers, backup agents, DNS aliases, service accounts and business dependencies must be verified separately. Zero visible dependencies is not approval. SQL Agent and system DBs may support external processes.
- 87: allocated file size is not consumed data, memory is a current sample, logical CPU is not licensed physical core count. Verify VM vCPU allocation, host topology, license model, edition, agreement and passive failover rights with licensing owner. Do not calculate savings from these fields alone.

## Proposed decision criteria (not a vendor standard)

| Classification | Evidence required |
|---|---|
| ACTIVE / BUSINESS USE CONFIRMED | Application owner or validated business workload evidence |
| INFRASTRUCTURE DEPENDENCY | HA/DR, replication, log shipping, shared service or other required function |
| LOW UTILIZATION / REVIEW | Low measured workload; ownership or cycle not yet validated |
| INACTIVE CANDIDATE | No confirmed business workload over an agreed observation period, complete collection and dependency review |
| UNKNOWN | Missing/failed collection, inadequate permissions, recent restart or incomplete history |
| APPROVED FOR DECOMMISSIONING | Separate formal business, DBA, infrastructure, security, backup/retention and change approval; never assigned automatically |

Before change approval: confirm owners, inbound dependencies, HA/DR role, monthly/quarterly batch cycles, backup and tested recovery, encryption keys/certificates, retention/legal requirements, rollback and license implications. Review storage/VM history separately. Keep approvals outside production SQL.

## Future centralized monitoring integration

Keep separate from daily Script 55 (no schema or mandatory Check ID changes). Store immutable captures centrally by instance identity + UTC capture time + collector ID, plus success/failure/permission evidence. Retain database identity and local startup epoch; compare counter deltas only when same identity and epoch and counters have not decreased, otherwise mark reset/unknown. For sessions use aggregated samples and distinguish successful empty captures from failed captures. Track expected host/instance coverage, business workload windows, HA/DR dependencies and owner-confirmed classifications. Never automatically stop services. No source instance tables or repository schema changes are included in this package.

## References

- https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-objects/sys-dm-db-index-usage-stats-transact-sql
- https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-views/sys-dm-exec-sessions-transact-sql
- https://learn.microsoft.com/en-us/sql/sql-server/install/file-locations-for-default-and-named-instances-of-sql-server
- https://learn.microsoft.com/en-us/troubleshoot/sql/releases/components-client-tools-versions
