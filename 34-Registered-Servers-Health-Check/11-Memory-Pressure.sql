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

------------------------------------------------------------
-- SECTION 1: Memory Pressure
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, m.total_physical_memory_kb/1024 AS OS_Total_MB, m.available_physical_memory_kb/1024 AS OS_Available_MB,
 p.physical_memory_in_use_kb/1024 AS SQL_Physical_MB, p.process_physical_memory_low, p.process_virtual_memory_low,
 m.system_low_memory_signal_state, m.system_memory_state_desc, c.Min_MB, c.Max_MB, k.Pending_Grants, k.PLE_Seconds,
 CASE WHEN p.process_physical_memory_low=1 OR p.process_virtual_memory_low=1 OR m.system_low_memory_signal_state=1 OR k.Pending_Grants>0 THEN 'WARNING' WHEN k.Pending_Grants IS NULL THEN 'REVIEW' ELSE 'INFO' END AS Status
FROM sys.dm_os_process_memory p CROSS JOIN sys.dm_os_sys_memory m
CROSS JOIN (SELECT
 (SELECT CONVERT(bigint,value_in_use) FROM sys.configurations WHERE name='min server memory (MB)') AS Min_MB,
 (SELECT CONVERT(bigint,value_in_use) FROM sys.configurations WHERE name='max server memory (MB)') AS Max_MB) c
CROSS JOIN (SELECT
 (SELECT MAX(cntr_value) FROM sys.dm_os_performance_counters WHERE object_name LIKE '%:Memory Manager' AND counter_name='Memory Grants Pending' AND cntr_value IS NOT NULL) AS Pending_Grants,
 (SELECT MAX(cntr_value) FROM sys.dm_os_performance_counters WHERE object_name LIKE '%:Buffer Manager' AND counter_name='Page life expectancy' AND cntr_value IS NOT NULL) AS PLE_Seconds) k;
