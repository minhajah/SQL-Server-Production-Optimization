/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 08-Backup-Status.sql
Purpose : Backup Status
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Backup Status
------------------------------------------------------------

DECLARE @FullMaxDays int=8, @LogMaxHours int=2; -- Example thresholds; align with backup policy.
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, d.name AS Database_Name, d.recovery_model_desc, d.state_desc,
 b.Full_Date, b.Diff_Date, b.Log_Date,
 CASE WHEN d.state<>0 OR d.group_database_id IS NOT NULL THEN 'REVIEW'
 WHEN b.Full_Date IS NULL OR b.Full_Date<DATEADD(DAY,-@FullMaxDays,GETDATE()) THEN 'WARNING'
 WHEN d.recovery_model_desc IN ('FULL','BULK_LOGGED') AND (b.Log_Date IS NULL OR b.Log_Date<DATEADD(HOUR,-@LogMaxHours,GETDATE())) THEN 'WARNING' ELSE 'OK' END AS Status
FROM sys.databases d OUTER APPLY (SELECT MAX(CASE WHEN type='D' THEN backup_finish_date END) AS Full_Date,
 MAX(CASE WHEN type='I' THEN backup_finish_date END) AS Diff_Date, MAX(CASE WHEN type='L' THEN backup_finish_date END) AS Log_Date
 FROM msdb.dbo.backupset b WHERE b.database_name=d.name AND b.backup_finish_date>=DATEADD(DAY,-30,GETDATE())) b
WHERE d.database_id<>2 AND d.source_database_id IS NULL;
-- Local msdb only; reconcile PPDM and AG replica history independently.
