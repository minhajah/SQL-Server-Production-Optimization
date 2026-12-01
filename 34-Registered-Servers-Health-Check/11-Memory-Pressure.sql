/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 11-Memory-Pressure.sql
Purpose : Memory Pressure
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
-- SECTION 2: Memory Pressure
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 11, CASE WHEN p.process_physical_memory_low=1 OR p.process_virtual_memory_low=1 OR m.system_low_memory_signal_state=1 THEN 'WARNING' ELSE 'INFO' END,'Memory',CONCAT('OS available MB=',m.available_physical_memory_kb/1024,'; SQL physical MB=',p.physical_memory_in_use_kb/1024,'; OS status=',m.system_memory_state_desc,'; SQL physical low=',p.process_physical_memory_low,'; SQL virtual low=',p.process_virtual_memory_low) FROM sys.dm_os_process_memory p CROSS JOIN sys.dm_os_sys_memory m;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=11) INSERT #RS34Findings VALUES (11,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
    INSERT #RS34Findings
    SELECT 11, CASE WHEN cntr_value > 0 THEN 'WARNING' ELSE 'INFO' END,
        'Memory grants pending', CONCAT('Count=',cntr_value)
    FROM sys.dm_os_performance_counters
    WHERE object_name LIKE '%:Memory Manager' AND counter_name = 'Memory Grants Pending';
    INSERT #RS34Findings
    SELECT 11, 'INFO', name, CONCAT('Configured MB=',value_in_use)
    FROM sys.configurations WHERE name IN ('min server memory (MB)','max server memory (MB)');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (11,'ERROR','Check failed',ERROR_MESSAGE());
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
