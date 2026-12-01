/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 12-Blocking-Long-Running-Queries.sql
Purpose : Blocking Long Running Queries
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
-- SECTION 2: Blocking Long Running Queries
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT TOP (50) 12, CASE WHEN blocking_session_id<>0 THEN 'WARNING' ELSE 'REVIEW' END,CONCAT('Session ',session_id),CONCAT('DB=',DB_NAME(database_id),'; blocker=',blocking_session_id,'; elapsed ms=',total_elapsed_time,'; wait=',wait_type,'; command=',command,'; query hash=',CONVERT(varchar(18),query_hash,1)) FROM sys.dm_exec_requests WHERE session_id<>@@SPID AND session_id>50 AND (blocking_session_id<>0 OR total_elapsed_time>300000) ORDER BY total_elapsed_time DESC;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=12) INSERT #RS34Findings VALUES (12,CASE WHEN HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER STATE')=1 OR IS_SRVROLEMEMBER('sysadmin')=1 THEN 'OK' ELSE 'REVIEW' END,'Coverage','No matching active requests at sample time');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (12,'ERROR','Check failed',ERROR_MESSAGE());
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
