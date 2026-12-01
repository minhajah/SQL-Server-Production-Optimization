/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 14-TempDB-Utilization.sql
Purpose : TempDB Utilization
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
-- SECTION 2: TempDB Utilization
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 14, 'INFO','tempdb',CONCAT('Data MB=',SUM(CONVERT(bigint,total_page_count))/128.0,'; unallocated MB=',SUM(CONVERT(bigint,unallocated_extent_page_count))/128.0,'; version store MB=',SUM(CONVERT(bigint,version_store_reserved_page_count))/128.0,'; internal MB=',SUM(CONVERT(bigint,internal_object_reserved_page_count))/128.0) FROM tempdb.sys.dm_db_file_space_usage;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=14) INSERT #RS34Findings VALUES (14,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (14,'ERROR','Check failed',ERROR_MESSAGE());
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
