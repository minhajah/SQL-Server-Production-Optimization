/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 18-IO-Latency.sql
Purpose : IO Latency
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
-- SECTION 2: IO Latency
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 18, CASE WHEN (v.num_of_reads>=100 AND v.io_stall_read_ms*1.0/NULLIF(v.num_of_reads,0)>30) OR (v.num_of_writes>=100 AND v.io_stall_write_ms*1.0/NULLIF(v.num_of_writes,0)>30) THEN 'WARNING' ELSE 'INFO' END,CONCAT(DB_NAME(v.database_id),'/',f.name),CONCAT('Read ms=',CAST(v.io_stall_read_ms*1.0/NULLIF(v.num_of_reads,0) AS decimal(19,2)),'; write ms=',CAST(v.io_stall_write_ms*1.0/NULLIF(v.num_of_writes,0) AS decimal(19,2)),'; reads=',v.num_of_reads,'; writes=',v.num_of_writes,'; cumulative') FROM sys.dm_io_virtual_file_stats(NULL,NULL) v JOIN sys.master_files f ON f.database_id=v.database_id AND f.file_id=v.file_id;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=18) INSERT #RS34Findings VALUES (18,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (18,'ERROR','Check failed',ERROR_MESSAGE());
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
