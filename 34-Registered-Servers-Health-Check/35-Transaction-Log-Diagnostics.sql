/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 35-Transaction-Log-Diagnostics.sql
Purpose : Investigate full logs, growth limits and oldest active transactions
Type    : Read-Only Monitoring Assessment
Impact  : Low to moderate - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;

-- Run independently, not across a Registered Servers group.
-- Result sets are diagnostic evidence, not automatic remediation.
------------------------------------------------------------
-- SECTION 1: Log utilization and truncation holdup
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name,d.name,d.state_desc,d.recovery_model_desc,d.log_reuse_wait_desc,
 l.total_log_size_mb,l.active_log_size_mb,l.total_vlf_count,l.active_vlf_count,l.log_truncation_holdup_reason,l.log_backup_time
FROM sys.databases d CROSS APPLY sys.dm_db_log_stats(d.database_id) l
WHERE d.state_desc='ONLINE' AND d.source_database_id IS NULL;
-- On AG secondaries log_stats exposes limited fields; NULL is unknown.

------------------------------------------------------------
-- SECTION 2: Log growth and volume capacity
------------------------------------------------------------

SELECT DB_NAME(f.database_id) AS Database_Name,f.name,f.physical_name,f.size/128.0 AS Size_MB,
 f.max_size AS Max_Size_Pages,f.growth AS Growth_Raw,f.is_percent_growth,
 v.volume_mount_point,v.available_bytes/1073741824.0 AS Volume_Free_GB
FROM sys.master_files f CROSS APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v WHERE f.type=1;

------------------------------------------------------------
-- SECTION 3: Active transactions with log usage
------------------------------------------------------------

SELECT TOP (50) DB_NAME(t.database_id) AS Database_Name,t.transaction_id,s.session_id,
 t.database_transaction_begin_time,t.database_transaction_log_bytes_used,t.database_transaction_log_bytes_reserved
FROM sys.dm_tran_database_transactions t LEFT JOIN sys.dm_tran_session_transactions s ON s.transaction_id=t.transaction_id
ORDER BY t.database_transaction_begin_time;
-- Verify PPDM/log backup and AG health; never shrink or switch recovery model automatically.
