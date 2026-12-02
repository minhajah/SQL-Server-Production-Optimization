/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 54-Resource-Capacity-Assessment.sql
Purpose : Resource Capacity Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Resource Capacity Assessment
------------------------------------------------------------
SELECT i.cpu_count,i.scheduler_count,i.physical_memory_kb/1024 AS RAM_MB,m.available_physical_memory_kb/1024 AS OS_Free_MB,p.physical_memory_in_use_kb/1024 AS SQL_Physical_MB,p.process_physical_memory_low,p.process_virtual_memory_low FROM sys.dm_os_sys_info i CROSS JOIN sys.dm_os_sys_memory m CROSS JOIN sys.dm_os_process_memory p;
SELECT name,value_in_use FROM sys.configurations WHERE name IN ('max server memory (MB)','min server memory (MB)','max degree of parallelism','cost threshold for parallelism','max worker threads');
SELECT DISTINCT v.volume_mount_point,v.total_bytes/1073741824.0 AS Total_GB,v.available_bytes/1073741824.0 AS Free_GB FROM sys.master_files f CROSS APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v;
-- No right-sizing recommendation from a single snapshot; use workload trends.
