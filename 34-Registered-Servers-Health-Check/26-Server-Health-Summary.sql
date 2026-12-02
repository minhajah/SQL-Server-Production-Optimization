/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 26-Server-Health-Summary.sql
Purpose : Server Health Summary
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validate history and DMV overhead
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
-- SECTION 2: Server Connectivity
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 1, 'INFO', 'Instance', CONCAT('Version=',CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')),'; Edition=',CONVERT(nvarchar(128),SERVERPROPERTY('Edition')),'; CPU=',cpu_count,'; RAM MB=',physical_memory_kb/1024,'; SQL start=',CONVERT(varchar(30),sqlserver_start_time,121)) FROM sys.dm_os_sys_info;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=1) INSERT #RS34Findings VALUES (1,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (1,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 3: SQL Service Status
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 2, CASE WHEN status_desc='Running' THEN 'OK' ELSE 'WARNING' END, servicename, CONCAT(status_desc,'; startup=',startup_type_desc) FROM sys.dm_server_services;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=2) INSERT #RS34Findings VALUES (2,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (2,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 4: Database Status
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 3, CASE WHEN state_desc='ONLINE' THEN 'OK' WHEN state_desc IN ('OFFLINE','RESTORING') THEN 'REVIEW' ELSE 'CRITICAL' END,name,CONCAT(state_desc,'; recovery=',recovery_model_desc,'; read only=',is_read_only) FROM sys.databases;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=3) INSERT #RS34Findings VALUES (3,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (3,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 5: Always On Health
------------------------------------------------------------

BEGIN TRY
IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0 INSERT #RS34Findings VALUES (4,'INFO','AG','HADR not enabled'); ELSE BEGIN
    INSERT #RS34Findings
    SELECT 4, CASE WHEN d.is_suspended=1 OR d.synchronization_state_desc='NOT SYNCHRONIZING' OR r.connected_state_desc='DISCONNECTED' THEN 'CRITICAL' WHEN d.synchronization_health_desc IS NULL THEN 'REVIEW' WHEN d.synchronization_health_desc<>'HEALTHY' OR d.log_send_queue_size>1048576 OR d.redo_queue_size>1048576 THEN 'WARNING' ELSE 'OK' END, CONCAT(g.name,'/',c.database_name,'/',a.replica_server_name), CONCAT('Role=',r.role_desc,'; sync=',d.synchronization_state_desc,'; mode=',a.availability_mode_desc,'; send KB=',d.log_send_queue_size,'; redo KB=',d.redo_queue_size,'; local=',d.is_local) FROM sys.dm_hadr_database_replica_states d JOIN sys.availability_groups g ON g.group_id=d.group_id JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id JOIN sys.availability_replicas a ON a.replica_id=d.replica_id LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id;
END;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=4) INSERT #RS34Findings VALUES (4,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (4,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 6: Disk Space
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT DISTINCT 5, CASE WHEN v.available_bytes*100.0/NULLIF(v.total_bytes,0)<10 THEN 'CRITICAL' WHEN v.available_bytes*100.0/NULLIF(v.total_bytes,0)<20 THEN 'WARNING' ELSE 'OK' END,v.volume_mount_point,CONCAT('Free GB=',CAST(v.available_bytes/1073741824.0 AS decimal(19,2)),'; free %=',CAST(v.available_bytes*100.0/NULLIF(v.total_bytes,0) AS decimal(9,2))) FROM sys.master_files f CROSS APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v WHERE v.total_bytes>0;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=5) INSERT #RS34Findings VALUES (5,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (5,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 7: Transaction Log Utilization
------------------------------------------------------------

BEGIN TRY
IF OBJECT_ID('tempdb..#RS34Log') IS NOT NULL DROP TABLE #RS34Log;
    CREATE TABLE #RS34Log (DatabaseName nvarchar(128), LogSizeMB float, UsedPct float, LogStatus int);
    INSERT #RS34Log EXEC ('DBCC SQLPERF(LOGSPACE) WITH NO_INFOMSGS');
    INSERT #RS34Findings SELECT 7, CASE WHEN UsedPct>=90 THEN 'WARNING' ELSE 'INFO' END,DatabaseName,CONCAT('Log MB=',LogSizeMB,'; used %=',UsedPct,'; reuse wait=',d.log_reuse_wait_desc) FROM #RS34Log AS l LEFT JOIN sys.databases AS d ON d.name=l.DatabaseName;
    DROP TABLE #RS34Log;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=7) INSERT #RS34Findings VALUES (7,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (7,'ERROR','Check failed',ERROR_MESSAGE());
    IF OBJECT_ID('tempdb..#RS34Log') IS NOT NULL DROP TABLE #RS34Log;
END CATCH;

------------------------------------------------------------
-- SECTION 8: Backup Status
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 8, CASE WHEN d.group_database_id IS NOT NULL OR d.state_desc<>'ONLINE' THEN 'REVIEW' WHEN b.full_date IS NULL OR b.full_date<DATEADD(day,-8,GETDATE()) THEN 'WARNING' WHEN d.recovery_model_desc IN ('FULL','BULK_LOGGED') AND (b.log_date IS NULL OR b.log_date<DATEADD(hour,-2,GETDATE())) THEN 'WARNING' ELSE 'OK' END,d.name,CONCAT('Local msdb only; full=',CONVERT(varchar(30),b.full_date,121),'; diff=',CONVERT(varchar(30),b.diff_date,121),'; log=',CONVERT(varchar(30),b.log_date,121),'; recovery=',d.recovery_model_desc) FROM sys.databases d OUTER APPLY (SELECT MAX(CASE WHEN type='D' THEN backup_finish_date END) full_date,MAX(CASE WHEN type='I' THEN backup_finish_date END) diff_date,MAX(CASE WHEN type='L' THEN backup_finish_date END) log_date FROM msdb.dbo.backupset b WHERE b.database_name=d.name AND b.backup_finish_date>=DATEADD(day,-30,GETDATE())) b WHERE d.database_id<>2 AND d.source_database_id IS NULL;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=8) INSERT #RS34Findings VALUES (8,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (8,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 9: SQL Agent Job Failures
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
-- SECTION 10: CPU Scheduler Pressure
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
-- SECTION 11: Memory Pressure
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
    SELECT 11, 'INFO', name, CONCAT('Configured MB=',CONVERT(nvarchar(128),value_in_use))
    FROM sys.configurations WHERE name IN ('min server memory (MB)','max server memory (MB)');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (11,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 12: Blocking Long Running Queries
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT TOP (50) 12, CASE WHEN blocking_session_id<>0 THEN 'WARNING' ELSE 'REVIEW' END,CONCAT('Session ',session_id),CONCAT('DB=',DB_NAME(database_id),'; blocker=',blocking_session_id,'; elapsed ms=',total_elapsed_time,'; wait=',wait_type,'; command=',command,'; query hash=',CONVERT(varchar(18),query_hash,1)) FROM sys.dm_exec_requests WHERE session_id<>@@SPID AND session_id IN (SELECT session_id FROM sys.dm_exec_sessions WHERE is_user_process=1) AND (blocking_session_id<>0 OR total_elapsed_time>300000) ORDER BY total_elapsed_time DESC;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=12) INSERT #RS34Findings VALUES (12,CASE WHEN HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER STATE')=1 OR HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER PERFORMANCE STATE')=1 OR IS_SRVROLEMEMBER('sysadmin')=1 THEN 'OK' ELSE 'REVIEW' END,'Coverage','No matching active requests at sample time');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (12,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 13: TempDB Utilization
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
-- SECTION 14: IO Latency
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
-- SECTION 15: Final Result
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS NVARCHAR(128)) AS Server_Name,
       SYSUTCDATETIME() AS Capture_Time_UTC,
       COUNT(DISTINCT Check_ID) AS Checks_Returned,
       SUM(CASE WHEN Status='ERROR' THEN 1 ELSE 0 END) AS Errors,
       SUM(CASE WHEN Status='CRITICAL' THEN 1 ELSE 0 END) AS Critical_Findings,
       SUM(CASE WHEN Status='WARNING' THEN 1 ELSE 0 END) AS Warnings,
       SUM(CASE WHEN Status='REVIEW' THEN 1 ELSE 0 END) AS Review_Findings,
       CASE WHEN MAX(CASE WHEN Status='CRITICAL' THEN 1 ELSE 0 END)=1 THEN 'CRITICAL'
            WHEN MAX(CASE WHEN Status='ERROR' THEN 1 ELSE 0 END)=1 THEN 'ERROR'
            WHEN MAX(CASE WHEN Status='WARNING' THEN 1 ELSE 0 END)=1 THEN 'WARNING'
            WHEN MAX(CASE WHEN Status='REVIEW' THEN 1 ELSE 0 END)=1 THEN 'REVIEW'
            ELSE 'NO FLAGGED FINDINGS' END AS Status
FROM #RS34Findings;

DROP TABLE #RS34Findings;
SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
