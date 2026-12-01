/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 09-SQL-Agent-Job-Failures.sql
Purpose : SQL Agent Job Failures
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
-- SECTION 2: SQL Agent Job Failures
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 9, 'WARNING',j.name,CONCAT('Failed run date=',h.run_date,'; time=',h.run_time,'; message=',LEFT(h.message,1500)) FROM msdb.dbo.sysjobhistory h JOIN msdb.dbo.sysjobs j ON j.job_id=h.job_id WHERE h.step_id=0 AND h.run_status=0 AND h.run_date>=CONVERT(int,CONVERT(char(8),DATEADD(day,-1,GETDATE()),112)) AND msdb.dbo.agent_datetime(h.run_date,h.run_time)>=DATEADD(hour,-24,GETDATE());
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=9) INSERT #RS34Findings VALUES (9,'INFO','Coverage','No failed outcomes in visible retained 24-hour history; verify Agent permissions');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (9,'ERROR','Check failed',ERROR_MESSAGE());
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
