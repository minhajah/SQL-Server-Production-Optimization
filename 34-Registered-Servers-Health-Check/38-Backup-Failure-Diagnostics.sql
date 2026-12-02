/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 38-Backup-Failure-Diagnostics.sql
Purpose : Investigate local backup history, recent job failures and recovery coverage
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
-- SECTION 1: Latest local backup evidence by type
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name,d.name,d.state_desc,d.recovery_model_desc,
 sys.fn_hadr_is_primary_replica(d.name) AS Is_AG_Primary,
 f.backup_finish_date AS Last_Full_Local,f.is_copy_only AS Full_Copy_Only,
 i.backup_finish_date AS Last_Diff_Local,l.backup_finish_date AS Last_Log_Local
FROM sys.databases d
OUTER APPLY (SELECT TOP (1) backup_finish_date,is_copy_only FROM msdb.dbo.backupset b WHERE b.database_name=d.name AND b.type='D' ORDER BY backup_finish_date DESC,backup_set_id DESC) f
OUTER APPLY (SELECT TOP (1) backup_finish_date FROM msdb.dbo.backupset b WHERE b.database_name=d.name AND b.type='I' ORDER BY backup_finish_date DESC,backup_set_id DESC) i
OUTER APPLY (SELECT TOP (1) backup_finish_date FROM msdb.dbo.backupset b WHERE b.database_name=d.name AND b.type='L' ORDER BY backup_finish_date DESC,backup_set_id DESC) l
WHERE d.database_id<>2 AND d.source_database_id IS NULL ORDER BY d.name;
-- Local history only: missing history is not proof of failure; renamed/recreated DBs need identity verification.

------------------------------------------------------------
-- SECTION 2: Recent visible failed Agent job outcomes
------------------------------------------------------------

SELECT TOP (100) j.name,h.run_date,h.run_time,h.run_duration,h.message
FROM msdb.dbo.sysjobhistory h JOIN msdb.dbo.sysjobs j ON j.job_id=h.job_id
WHERE h.step_id=0 AND h.run_status=0 AND h.run_date>=CONVERT(int,CONVERT(char(8),DATEADD(day,-7,GETDATE()),112))
ORDER BY h.instance_id DESC;
-- Includes all jobs, not only backups; PPDM failures may not appear here.

------------------------------------------------------------
-- SECTION 3: Current backup and restore requests
------------------------------------------------------------

SELECT session_id,DB_NAME(database_id) AS Database_Name,command,start_time,percent_complete,wait_type
FROM sys.dm_exec_requests WHERE command LIKE 'BACKUP%' OR command LIKE 'RESTORE%';
-- Verify PPDM catalog, retention, log chain and approved restore tests independently. No backup or restore is initiated.
