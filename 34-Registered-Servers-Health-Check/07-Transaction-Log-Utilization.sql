/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 07-Transaction-Log-Utilization.sql
Purpose : Transaction Log Utilization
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
-- SECTION 2: Transaction Log Utilization
------------------------------------------------------------

BEGIN TRY
CREATE TABLE #RS34Log (DatabaseName nvarchar(128), LogSizeMB float, UsedPct float, LogStatus int);
    INSERT #RS34Log EXEC ('DBCC SQLPERF(LOGSPACE) WITH NO_INFOMSGS');
    INSERT #RS34Findings SELECT 7, CASE WHEN UsedPct>=90 THEN 'WARNING' ELSE 'INFO' END,DatabaseName,CONCAT('Log MB=',LogSizeMB,'; used %=',UsedPct,'; reuse wait=',d.log_reuse_wait_desc) FROM #RS34Log AS l LEFT JOIN sys.databases AS d ON d.name=l.DatabaseName;
    DROP TABLE #RS34Log;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=7) INSERT #RS34Findings VALUES (7,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (7,'ERROR','Check failed',ERROR_MESSAGE());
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
