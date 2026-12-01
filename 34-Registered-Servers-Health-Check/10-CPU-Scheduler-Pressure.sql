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
-- SECTION 2: CPU Scheduler Pressure
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 10, CASE WHEN SUM(runnable_tasks_count)>COUNT(*) THEN 'WARNING' ELSE 'INFO' END,'Visible schedulers',CONCAT('Runnable tasks=',SUM(runnable_tasks_count),'; schedulers=',COUNT(*),'; current workers=',SUM(current_workers_count),'; instantaneous sample, not CPU percentage') FROM sys.dm_os_schedulers WHERE status='VISIBLE ONLINE';
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=10) INSERT #RS34Findings VALUES (10,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
    DECLARE @CpuXml XML, @CpuTick BIGINT, @NowTick BIGINT, @SqlCpu INT, @IdleCpu INT;
    SELECT @NowTick = ms_ticks FROM sys.dm_os_sys_info;
    SELECT TOP (1) @CpuXml = TRY_CAST(record AS XML), @CpuTick = [timestamp]
    FROM sys.dm_os_ring_buffers WHERE ring_buffer_type = 'RING_BUFFER_SCHEDULER_MONITOR'
        AND record LIKE '%<SystemHealth>%' ORDER BY [timestamp] DESC;
    SELECT @SqlCpu = @CpuXml.value('(/Record/SchedulerMonitorEvent/SystemHealth/ProcessUtilization)[1]','int'),
           @IdleCpu = @CpuXml.value('(/Record/SchedulerMonitorEvent/SystemHealth/SystemIdle)[1]','int');
    INSERT #RS34Findings VALUES (10,
        CASE WHEN @SqlCpu BETWEEN 0 AND 100 AND @IdleCpu BETWEEN 0 AND 100 AND @SqlCpu+@IdleCpu <= 100
                  AND @NowTick-@CpuTick BETWEEN 0 AND 180000 THEN 'INFO' ELSE 'REVIEW' END,
        'CPU sample', CONCAT('SQL %=',@SqlCpu,'; total %=',100-@IdleCpu,'; sample age seconds=',(@NowTick-@CpuTick)/1000,
        '; ring-buffer estimate, not a sustained average'));
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (10,'ERROR','Check failed',ERROR_MESSAGE());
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
