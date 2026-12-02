/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 32-Memory-Root-Cause-Analysis.sql
Purpose : Investigate OS memory, SQL pressure and memory grants
Type    : Read-Only Monitoring Assessment
Impact  : Low to moderate - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;

-- Run independently, not across a Registered Servers group.
-- Result sets are diagnostic evidence, not automatic remediation.
------------------------------------------------------------
-- SECTION 1: OS and SQL process memory
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC,
 m.total_physical_memory_kb/1024.0 AS OS_Total_MB,m.available_physical_memory_kb/1024.0 AS OS_Free_MB,
 m.system_memory_state_desc,m.system_low_memory_signal_state,p.physical_memory_in_use_kb/1024.0 AS SQL_Physical_MB,
 p.process_physical_memory_low,p.process_virtual_memory_low
FROM sys.dm_os_sys_memory m CROSS JOIN sys.dm_os_process_memory p;
SELECT name,value_in_use FROM sys.configurations WHERE name IN ('min server memory (MB)','max server memory (MB)');

------------------------------------------------------------
-- SECTION 2: Memory pressure counters and clerks
------------------------------------------------------------

SELECT object_name,counter_name,instance_name,cntr_value
FROM sys.dm_os_performance_counters
WHERE counter_name IN ('Memory Grants Pending','Memory Grants Outstanding','Page life expectancy','Total Server Memory (KB)','Target Server Memory (KB)');
SELECT TOP (20) type,SUM(pages_kb)/1024.0 AS Pages_MB
FROM sys.dm_os_memory_clerks WHERE pages_kb IS NOT NULL GROUP BY type ORDER BY Pages_MB DESC;

------------------------------------------------------------
-- SECTION 3: Current grant requests
------------------------------------------------------------

SELECT TOP (30) session_id,request_id,request_time,grant_time,requested_memory_kb,granted_memory_kb,
 used_memory_kb,max_used_memory_kb,wait_time_ms,dop,plan_handle
FROM sys.dm_exec_query_memory_grants ORDER BY CASE WHEN grant_time IS NULL THEN 0 ELSE 1 END,requested_memory_kb DESC;
-- No grants pending at one instant does not prove absence of pressure.
