# Module 31 — Registered Servers Health Check

Version 0.1 | SQL Server 2019/2022 target | SSMS multi-server queries

## Setup
1. SSMS Ctrl+Alt+G; create Local Server Groups and register physical SQL instances (not just listeners). Group by environment/site rather than mutable AG roles.
2. Right-click group > New Query. In SSMS multi-server results settings enable Merge results.
3. Run 31-01 against one UAT instance, then a small group. Compare connected count with inventory; unreachable servers produce no row.
4. Run 31-24 daily. Save grid results securely with capture date. Filter ERROR, CRITICAL, WARNING and REVIEW.

## Safety and prerequisites
No permanent objects, jobs, configuration changes, application table scans or Internet access. Session-local temp tables are used; DBCC SQLPERF(LOGSPACE) is a read-only diagnostic, not CHECKDB. Test workload and permissions before production. Run with approved monitoring credentials; SQL Server 2019 typically requires VIEW SERVER STATE, SQL Server 2022 may require VIEW SERVER PERFORMANCE STATE or VIEW SERVER SECURITY STATE depending on DMV; msdb visibility and DBCC permissions must also be verified. Do not grant sysadmin merely to run monitoring. Some metadata is filtered silently by permissions. SQL Server runtime testing has not been performed.

## Status interpretation
OK = local check passed its heuristic, not certified healthy. INFO = observation, REVIEW = context or coverage required, WARNING/CRITICAL = investigate, ERROR = check failed. Thresholds are initial examples, not SLAs. No rows are not proof of health. Disk check covers SQL file volumes only. AG queues are snapshots; asynchronous replicas may legitimately be SYNCHRONIZING. Backup history is local msdb only: reconcile across replicas and PPDM, verify restore capability, and customize the 8-day full / 2-hour log thresholds. Job failures cover retained visible history (24 hours). CPU script measures scheduler pressure, not utilization percentage. I/O, waits and query cache are cumulative, not daily deltas. Growth requires saved snapshots. Security review is not an audit trail; maintenance names are heuristics. File allocation is not internal free space. Integrity property availability depends on version. Query text is intentionally excluded.

## Scripts
- `31-01-Server-Connectivity.sql` — Server Connectivity
- `31-02-SQL-Service-Status.sql` — SQL Service Status
- `31-03-Database-Status.sql` — Database Status
- `31-04-Always-On-Health.sql` — Always On Health
- `31-05-Disk-Space.sql` — Disk Space
- `31-06-Database-File-Allocation.sql` — Database File Allocation
- `31-07-Transaction-Log-Utilization.sql` — Transaction Log Utilization
- `31-08-Backup-Status.sql` — Backup Status
- `31-09-SQL-Agent-Job-Failures.sql` — SQL Agent Job Failures
- `31-10-CPU-Scheduler-Pressure.sql` — CPU Scheduler Pressure
- `31-11-Memory-Pressure.sql` — Memory Pressure
- `31-12-Blocking-Long-Running-Queries.sql` — Blocking Long Running Queries
- `31-14-TempDB-Utilization.sql` — TempDB Utilization
- `31-16-High-Resource-Queries.sql` — High Resource Queries
- `31-17-Wait-Statistics.sql` — Wait Statistics
- `31-18-IO-Latency.sql` — IO Latency
- `31-19-Database-Growth-Baseline.sql` — Database Growth Baseline
- `31-20-Maintenance-Job-Status.sql` — Maintenance Job Status
- `31-21-Integrity-Check-Status.sql` — Integrity Check Status
- `31-22-Configuration-Review.sql` — Configuration Review
- `31-23-Security-Review.sql` — Security Review
- `31-24-Daily-Health-Check.sql` — combines checks 01–05, 07–12, 14 and 18 in one grid.

## Pending coverage
31-13 deadlock history and 31-15 critical error log are reserved for a later version (bounded XE/error-log collection). Internal data file free space, actual CPU percentage, historical delta calculations, HTML and central collection are also pending. Detailed query, wait, file, security and weekly checks are separate to keep daily runs lighter.

## References
- https://learn.microsoft.com/en-us/ssms/register-servers/execute-statements-against-multiple-servers-simultaneously
- https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-objects/sys-dm-hadr-database-replica-states-transact-sql
- https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-objects/sys-dm-os-volume-stats-transact-sql
