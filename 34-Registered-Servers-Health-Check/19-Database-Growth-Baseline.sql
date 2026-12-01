/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 19-Database-Growth-Baseline.sql
Purpose : Database Growth Baseline
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand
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
-- SECTION 2: Database Growth Baseline
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 19, 'INFO',DB_NAME(database_id),CONCAT('Data MB=',SUM(CASE WHEN type=0 THEN CONVERT(bigint,size) ELSE 0 END)/128.0,'; log MB=',SUM(CASE WHEN type=1 THEN CONVERT(bigint,size) ELSE 0 END)/128.0,'; export and compare snapshots') FROM sys.master_files GROUP BY database_id;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=19) INSERT #RS34Findings VALUES (19,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (19,'ERROR','Check failed',ERROR_MESSAGE());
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
