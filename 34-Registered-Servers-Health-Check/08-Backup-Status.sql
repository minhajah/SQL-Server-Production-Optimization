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
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

------------------------------------------------------------
-- SECTION 1: Assessment Data Structure
------------------------------------------------------------

IF OBJECT_ID('tempdb..#RS34Findings') IS NOT NULL
    DROP TABLE #RS34Findings;

CREATE TABLE #RS34Findings
(
    Check_ID INT,
    Status VARCHAR(12),
    Item NVARCHAR(512),
    Finding NVARCHAR(4000)
);

------------------------------------------------------------
-- SECTION 2: Backup Status
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 8, CASE WHEN sys.fn_hadr_is_primary_replica(d.name)=0 OR d.state_desc<>'ONLINE' THEN 'REVIEW' WHEN b.full_date IS NULL OR b.full_date<DATEADD(day,-8,GETDATE()) THEN 'WARNING' WHEN d.recovery_model_desc IN ('FULL','BULK_LOGGED') AND (b.log_date IS NULL OR b.log_date<DATEADD(hour,-2,GETDATE())) THEN 'WARNING' ELSE 'OK' END,d.name,CONCAT('Local msdb only; full=',CONVERT(varchar(30),b.full_date,121),'; diff=',CONVERT(varchar(30),b.diff_date,121),'; log=',CONVERT(varchar(30),b.log_date,121),'; recovery=',d.recovery_model_desc) FROM sys.databases d OUTER APPLY (SELECT MAX(CASE WHEN type='D' THEN backup_finish_date END) full_date,MAX(CASE WHEN type='I' THEN backup_finish_date END) diff_date,MAX(CASE WHEN type='L' THEN backup_finish_date END) log_date FROM msdb.dbo.backupset b WHERE b.database_name=d.name AND b.backup_finish_date>=DATEADD(day,-30,GETDATE())) b WHERE d.database_id<>2 AND d.source_database_id IS NULL;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=8) INSERT #RS34Findings VALUES (8,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (8,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 3: Final Result
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS NVARCHAR(128)) AS Server_Name,
       SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID, Status, Item, Finding
FROM #RS34Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;

DROP TABLE #RS34Findings;
SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
