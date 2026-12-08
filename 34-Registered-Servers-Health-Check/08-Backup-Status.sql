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

-- Example thresholds, not confirmed PPDM policy. Set consistently in 08 and 24-26.
DECLARE @RSFullDays int=8, @RSLogMinutes int=120, @RSDiffHours int=26,
        @RSRequireDiff bit=0, @RSLocalHistoryAuthoritative bit=0;
DECLARE @RSBackupNow datetime=GETDATE(); -- msdb backup dates are server-local
;WITH B AS (
    SELECT d.name AS Database_Name,d.recovery_model_desc,d.state_desc,d.group_database_id,
           b.Full_Date,b.Diff_Date,b.Log_Date
    FROM sys.databases d
    LEFT JOIN sys.database_recovery_status drs ON drs.database_id=d.database_id
    OUTER APPLY (SELECT
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='D'
           AND ISNULL(bs.is_damaged,0)=0
           AND bs.database_guid=drs.database_guid
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Full_Date,
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='I'
           AND ISNULL(bs.is_damaged,0)=0
           AND bs.database_guid=drs.database_guid
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Diff_Date,
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='L'
           AND ISNULL(bs.is_damaged,0)=0
           AND bs.database_guid=drs.database_guid
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Log_Date) b
    WHERE d.database_id<>2 AND d.source_database_id IS NULL
), R AS (
    SELECT *, CASE WHEN state_desc<>'ONLINE' THEN 'Database not online'
         WHEN group_database_id IS NOT NULL THEN 'AG: reconcile replica and PPDM history'
         WHEN Full_Date IS NULL THEN 'No matching undamaged local full history in 30 days (check database identity and backup platform)'
         WHEN Full_Date> @RSBackupNow OR Log_Date>@RSBackupNow OR Diff_Date>@RSBackupNow THEN 'Backup timestamp later than local clock'
         WHEN Full_Date<DATEADD(day,-@RSFullDays,@RSBackupNow) THEN 'Local full older than threshold'
         WHEN recovery_model_desc IN ('FULL','BULK_LOGGED') AND Log_Date IS NULL THEN 'No local log history in 30 days'
         WHEN recovery_model_desc IN ('FULL','BULK_LOGGED') AND Log_Date<DATEADD(minute,-@RSLogMinutes,@RSBackupNow) THEN 'Local log older than threshold'
         WHEN @RSRequireDiff=1 AND (Diff_Date IS NULL OR Diff_Date<DATEADD(hour,-@RSDiffHours,@RSBackupNow)) THEN 'Local differential missing or older than threshold'
         ELSE 'Matching local history meets example thresholds' END AS Reason
    FROM B
), A AS (
    SELECT *, CASE WHEN Reason='Matching local history meets example thresholds' THEN 'OK'
                   WHEN state_desc<>'ONLINE' OR group_database_id IS NOT NULL OR @RSLocalHistoryAuthoritative=0 OR Reason='Backup timestamp later than local clock' THEN 'REVIEW'
                   ELSE 'WARNING' END AS Status FROM R
)
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, Database_Name,recovery_model_desc,state_desc,Full_Date,Diff_Date,Log_Date,DATEDIFF_BIG(minute,Log_Date,@RSBackupNow) AS Log_Age_Minutes,@RSLogMinutes AS Log_Threshold_Minutes,Reason,Status FROM A ORDER BY Database_Name;
