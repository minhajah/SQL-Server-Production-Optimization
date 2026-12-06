# Script 55 – technical export v2.0

Original 25 SQL output columns retained in their original order, with Export_Schema updated. SSMS may prepend its registered server name. New fields are appended; NULL = not applicable, unavailable or not convertible. One row per finding; never sum repeated instance inventory.

The extra fields are parsed from the existing controlled finding text at export time; no extra DMV collection, no additional I/O sample. The Finding and Item columns are retained. The parsing is scoped by Check ID. Date columns are server-local unless named UTC. A CHECKDB date of 1900-01-01 is exported as NULL in the typed column.

| Column | Check ID | Source key | SQL type |
|---|---:|---|---|
| AG_Role | 04 | `Role` | `nvarchar(512)` |
| AG_Sync_State | 04 | `sync` | `nvarchar(512)` |
| AG_Commit_Mode | 04 | `mode` | `nvarchar(512)` |
| AG_Send_Queue_KB | 04 | `send KB` | `bigint` |
| AG_Redo_Queue_KB | 04 | `redo KB` | `bigint` |
| AG_Is_Local | 04 | `local` | `bigint` |
| Disk_Free_GB | 05 | `Free GB` | `decimal(28,6)` |
| Disk_Free_Pct | 05 | `free %` | `decimal(28,6)` |
| Log_Size_MB | 07 | `Log MB` | `decimal(28,6)` |
| Log_Used_Pct | 07 | `used %` | `decimal(28,6)` |
| Log_Free_MB | 07 | `free MB` | `decimal(28,6)` |
| Log_Volume_Free_MB | 07 | `minimum log volume free MB` | `decimal(28,6)` |
| Log_Reuse_Wait | 07 | `reuse wait` | `nvarchar(512)` |
| Log_Growable_Files | 07 | `files with estimated growth capacity` | `bigint` |
| Backup_Full_Local | 08 | `full` | `datetime2(3)` |
| Backup_Diff_Local | 08 | `diff` | `datetime2(3)` |
| Backup_Log_Local | 08 | `log` | `datetime2(3)` |
| Backup_Log_Age_Min | 08 | `log age min` | `bigint` |
| Backup_Log_Threshold_Min | 08 | `log threshold min` | `bigint` |
| Backup_Recovery_Model | 08 | `recovery` | `nvarchar(512)` |
| CPU_SQL_Pct | 10 | `SQL %` | `bigint` |
| CPU_Total_Pct | 10 | `total %` | `bigint` |
| CPU_Sample_Age_Sec | 10 | `sample age seconds` | `bigint` |
| CPU_Runnable_Tasks | 10 | `Runnable tasks` | `bigint` |
| CPU_Schedulers | 10 | `schedulers` | `bigint` |
| CPU_Workers | 10 | `current workers` | `bigint` |
| Memory_OS_Available_MB | 11 | `OS available MB` | `bigint` |
| Memory_SQL_Physical_MB | 11 | `SQL physical MB` | `bigint` |
| Memory_Grants_Pending | 11 | `Count` | `bigint` |
| Memory_Configured_MB | 11 | `Configured MB` | `bigint` |
| Memory_SQL_Physical_Low | 11 | `SQL physical low` | `bigint` |
| Memory_SQL_Virtual_Low | 11 | `SQL virtual low` | `bigint` |
| Memory_OS_State | 11 | `OS status` | `nvarchar(512)` |
| Request_Database | 12 | `DB` | `nvarchar(512)` |
| Request_Wait | 12 | `wait` | `nvarchar(512)` |
| Request_Command | 12 | `command` | `nvarchar(512)` |
| Request_Blocker_ID | 12 | `blocker` | `bigint` |
| Request_Elapsed_MS | 12 | `elapsed ms` | `bigint` |
| Request_Open_Transactions | 12 | `open transactions` | `bigint` |
| Request_Is_Blocker | 12 | `is blocker` | `bigint` |
| TempDB_Data_MB | 14 | `Data MB` | `decimal(28,6)` |
| TempDB_Unallocated_MB | 14 | `unallocated MB` | `decimal(28,6)` |
| TempDB_Version_Store_MB | 14 | `version store MB` | `decimal(28,6)` |
| TempDB_Internal_MB | 14 | `internal MB` | `decimal(28,6)` |
| IO_File_Type | 18 | `Type` | `nvarchar(512)` |
| IO_Current_Read_MS | 18 | `current read ms` | `decimal(28,6)` |
| IO_Current_Write_MS | 18 | `current write ms` | `decimal(28,6)` |
| IO_Historical_Read_MS | 18 | `historical read ms` | `decimal(28,6)` |
| IO_Historical_Write_MS | 18 | `historical write ms` | `decimal(28,6)` |
| IO_Interval_Reads | 18 | `interval reads` | `bigint` |
| IO_Interval_Writes | 18 | `interval writes` | `bigint` |
| IO_Valid_Sample | 18 | `valid sample` | `bigint` |
| IO_Approx_Seconds | 18 | `approx seconds` | `bigint` |
| Maintenance_Candidate_Jobs | 39 | `Candidate jobs` | `bigint` |
| Maintenance_Enabled_Jobs | 39 | `enabled` | `bigint` |
| Maintenance_Enabled_Schedule | 39 | `enabled schedule` | `bigint` |
| Maintenance_Recent_Success | 39 | `recent successful job outcomes` | `bigint` |
| Maintenance_Latest_Failed | 39 | `latest failed outcomes` | `bigint` |
| Maintenance_Age_Limit_Days | 39 | `example age limit days` | `bigint` |
| Maintenance_Last_Good_CHECKDB | 39 | `Last good CHECKDB` | `datetime2(3)` |
| Suspect_Page_Event | 40 | `Suspect page event` | `bigint` |
| Suspect_Page_Error_Count | 40 | `errors` | `bigint` |
| Growth_File_Type | 41 | `Type` | `nvarchar(512)` |
| Growth_Allocated_MB | 41 | `allocated MB` | `decimal(28,6)` |
| Growth_Volume_Free_MB | 41 | `volume free MB` | `decimal(28,6)` |
| Growth_Max_Pages | 41 | `max pages` | `bigint` |
| Growth_Value | 41 | `growth` | `bigint` |
| Growth_Is_Percent | 41 | `percent growth` | `bigint` |
| Error_Log_Size_Bytes | 42 | `Size bytes` | `bigint` |
| Query_Store_Desired | 48 | `Desired` | `nvarchar(512)` |
| Query_Store_Actual | 48 | `actual` | `nvarchar(512)` |
| Query_Store_Readonly_Reason | 48 | `readonly reason` | `bigint` |
| Query_Store_Used_MB | 48 | `used MB` | `bigint` |
| Query_Store_Max_MB | 48 | `max MB` | `bigint` |
| Job_Running_Min | 53 | `Running minutes` | `bigint` |
| Job_Failed_Run_Date | 09 | `Failed run date` | `bigint` |
| Job_Failed_Run_Time | 09 | `time` | `bigint` |
| Service_Startup | 02 | `startup` | `nvarchar(512)` |
| DB_Recovery_Model | 03 | `recovery` | `nvarchar(512)` |
| DB_Read_Only | 03 | `read only` | `bigint` |

## Limitations
- CPU is a ring-buffer estimate; check sample age and status. I/O averages with low operation counts are not evidence of sustained latency.
- Backup dates reflect local msdb only; verify PPDM and replicas.
- Maintenance candidates are heuristic, not proof of per-database maintenance.
- File paths and detailed execution plans are not included in this export; use individual diagnostics.
- Static file comparison and equivalent parsing against book3.csv were performed; SQL Server runtime execution is not verified. Test on UAT before production.
- Preserve the raw Finding column and all original headers. Export with headers enabled.


## AG evidence revision (schema unchanged)
Check ID 04 retains its original first six Finding tokens and appends `issue`, `connected`, `suspended`, `suspend reason`, `health`, `DB state`, `send KB/s`, `redo KB/s`, `send ETA sec`, `redo ETA sec`, `last error`, `last error local time`. These are text tokens, not additional CSV columns. Missing values are blank/UNKNOWN. A replica-only observation uses `<replica>` as database placeholder. See README for interpretation.

## Security and worker extension

IDs 67 and 70 use existing Item/Finding columns. 105 SQL columns and 55-v2.0 remain unchanged. Expected distinct daily IDs: 22. Update Excel reference mapping and any hardcoded count/filter; 68/69 are separate diagnostics.
