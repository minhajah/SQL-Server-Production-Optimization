/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 10-CPU-Scheduler-Pressure.sql
Purpose : CPU Scheduler Pressure
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: CPU Scheduler Pressure
------------------------------------------------------------

DECLARE @CpuXml xml, @CpuTick bigint, @NowTick bigint, @SqlCpu int, @IdleCpu int;
SELECT @NowTick=ms_ticks FROM sys.dm_os_sys_info;
SELECT TOP (1) @CpuXml=TRY_CAST(record AS xml), @CpuTick=[timestamp]
FROM sys.dm_os_ring_buffers WHERE ring_buffer_type='RING_BUFFER_SCHEDULER_MONITOR' AND record LIKE '%<SystemHealth>%' ORDER BY [timestamp] DESC;
IF @CpuXml IS NOT NULL
SELECT @SqlCpu=@CpuXml.value('(/Record/SchedulerMonitorEvent/SystemHealth/ProcessUtilization)[1]','int'), @IdleCpu=@CpuXml.value('(/Record/SchedulerMonitorEvent/SystemHealth/SystemIdle)[1]','int');
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, COUNT(*) AS Visible_Schedulers, SUM(CONVERT(bigint,runnable_tasks_count)) AS Runnable_Tasks,
 SUM(CONVERT(bigint,current_workers_count)) AS Current_Workers,
 CASE WHEN @SqlCpu BETWEEN 0 AND 100 AND @IdleCpu BETWEEN 0 AND 100 AND @SqlCpu+@IdleCpu<=100 AND @NowTick-@CpuTick BETWEEN 0 AND 180000 THEN @SqlCpu END AS SQL_CPU_Pct,
 CASE WHEN @SqlCpu BETWEEN 0 AND 100 AND @IdleCpu BETWEEN 0 AND 100 AND @SqlCpu+@IdleCpu<=100 AND @NowTick-@CpuTick BETWEEN 0 AND 180000 THEN 100-@IdleCpu END AS Total_CPU_Pct,
 (@NowTick-@CpuTick)/1000 AS CPU_Sample_Age_Seconds,
 CASE WHEN COUNT(*)=0 THEN 'REVIEW' WHEN SUM(CONVERT(bigint,runnable_tasks_count))>COUNT(*) THEN 'WARNING' ELSE 'INFO' END AS Status
FROM sys.dm_os_schedulers WHERE status='VISIBLE ONLINE';
-- Ring-buffer estimates are best effort; NULL means unavailable/stale.
