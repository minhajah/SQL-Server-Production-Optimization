/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 44-Database-Recovery-Readiness.sql
Purpose : Database Recovery Readiness
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Database Recovery Readiness
------------------------------------------------------------
SELECT d.name,d.recovery_model_desc,d.state_desc,b.backup_finish_date AS Last_Local_Full,
 l.backup_finish_date AS Last_Local_Log,r.restore_date AS Last_Local_Restore,
 b.first_lsn,b.last_lsn,b.checkpoint_lsn,b.database_backup_lsn,b.has_backup_checksums,b.is_copy_only,
 CAST('REVIEW' AS varchar(10)) AS Recovery_Status,
 CAST('Local matching history only (30 days); verify chain, media, offsite and isolated restore test' AS varchar(150)) AS Recovery_Evidence
FROM sys.databases d
LEFT JOIN sys.database_recovery_status drs ON drs.database_id=d.database_id
OUTER APPLY (SELECT TOP (1) * FROM msdb.dbo.backupset WHERE database_name=d.name AND database_guid=drs.database_guid AND ISNULL(is_damaged,0)=0 AND type='D' AND backup_finish_date>=DATEADD(day,-30,GETDATE()) ORDER BY backup_finish_date DESC, backup_set_id DESC) b
OUTER APPLY (SELECT TOP (1) backup_finish_date FROM msdb.dbo.backupset WHERE database_name=d.name AND database_guid=drs.database_guid AND ISNULL(is_damaged,0)=0 AND type='L' AND backup_finish_date>=DATEADD(day,-30,GETDATE()) ORDER BY backup_finish_date DESC, backup_set_id DESC) l
OUTER APPLY (SELECT TOP (1) restore_date FROM msdb.dbo.restorehistory WHERE destination_database_name=d.name ORDER BY restore_date DESC) r
WHERE d.database_id<>2 AND d.source_database_id IS NULL;
-- Local history is not proof of a usable chain or tested restore; verify PPDM and offsite copies.
