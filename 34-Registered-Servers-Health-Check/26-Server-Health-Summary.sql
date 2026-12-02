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
DECLARE @RS34Log TABLE (DatabaseName nvarchar(128), LogSizeMB float, UsedPct float, LogStatus int);
INSERT @RS34Log EXEC ('DBCC SQLPERF(LOGSPACE) WITH NO_INFOMSGS');
;WITH L AS (
    SELECT l.*, d.log_reuse_wait_desc,
        g.GrowableFiles, g.MinVolumeFreeMB,
        CASE WHEN l.UsedPct >= 95 AND (d.log_reuse_wait_desc IS NULL OR d.log_reuse_wait_desc <> 'NOTHING' OR ISNULL(g.GrowableFiles,0)=0) THEN 'CRITICAL'
             WHEN l.UsedPct >= 90 THEN 'WARNING' ELSE 'INFO' END AS Status
    FROM @RS34Log l LEFT JOIN sys.databases d ON d.name=l.DatabaseName
    OUTER APPLY (
        SELECT SUM(CASE WHEN f.growth>0 AND (f.max_size=-1 OR f.max_size>f.size)
                         AND v.available_bytes >= x.NextGrowthBytes
                         AND (f.max_size=-1 OR (CONVERT(bigint,f.max_size)-f.size)*8192 >= x.NextGrowthBytes)
                        THEN 1 ELSE 0 END) AS GrowableFiles,
               (SELECT MIN(v2.available_bytes/1048576.0)
                FROM sys.master_files f2
                CROSS APPLY sys.dm_os_volume_stats(f2.database_id,f2.file_id) v2
                WHERE f2.database_id=d.database_id AND f2.type=1 AND f2.state=0
                  AND v2.available_bytes IS NOT NULL) AS MinVolumeFreeMB
        FROM sys.master_files f
        OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v
        CROSS APPLY (SELECT CASE WHEN f.is_percent_growth=1 THEN CEILING(CONVERT(decimal(28,4),f.size)*f.growth/100.0/8)*65536 ELSE CONVERT(bigint,f.growth)*8192 END AS NextGrowthBytes) x
        WHERE f.database_id=d.database_id AND f.type=1 AND f.state=0
    ) g
)
INSERT #RS34Findings SELECT 7,Status,DatabaseName,CONCAT('Log MB=',LogSizeMB,'; used %=',UsedPct,'; free MB=',CAST(LogSizeMB*(100-UsedPct)/100 AS decimal(19,2)),'; reuse wait=',log_reuse_wait_desc,'; files with estimated growth capacity=',GrowableFiles,'; minimum log volume free MB=',MinVolumeFreeMB) FROM L;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=7) INSERT #RS34Findings VALUES (7,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (7,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 8: Backup Status
------------------------------------------------------------

BEGIN TRY
-- Example thresholds, not confirmed PPDM policy. Set consistently in 08 and 24-26.
DECLARE @RSFullDays int=8, @RSLogMinutes int=120, @RSDiffHours int=26,
        @RSRequireDiff bit=0, @RSLocalHistoryAuthoritative bit=0;
DECLARE @RSBackupNow datetime=GETDATE(); -- msdb backup dates are server-local
;WITH B AS (
    SELECT d.name AS Database_Name,d.recovery_model_desc,d.state_desc,d.group_database_id,
           b.Full_Date,b.Diff_Date,b.Log_Date
    FROM sys.databases d
    OUTER APPLY (SELECT
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='D'
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Full_Date,
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='I'
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Diff_Date,
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='L'
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Log_Date) b
    WHERE d.database_id<>2 AND d.source_database_id IS NULL
), R AS (
    SELECT *, CASE WHEN state_desc<>'ONLINE' THEN 'Database not online'
         WHEN group_database_id IS NOT NULL THEN 'AG: reconcile replica and PPDM history'
         WHEN Full_Date IS NULL THEN 'No local full history in 30 days'
         WHEN Full_Date> @RSBackupNow OR Log_Date>@RSBackupNow OR Diff_Date>@RSBackupNow THEN 'Backup timestamp later than local clock'
         WHEN Full_Date<DATEADD(day,-@RSFullDays,@RSBackupNow) THEN 'Local full older than threshold'
         WHEN recovery_model_desc IN ('FULL','BULK_LOGGED') AND Log_Date IS NULL THEN 'No local log history in 30 days'
         WHEN recovery_model_desc IN ('FULL','BULK_LOGGED') AND Log_Date<DATEADD(minute,-@RSLogMinutes,@RSBackupNow) THEN 'Local log older than threshold'
         WHEN @RSRequireDiff=1 AND (Diff_Date IS NULL OR Diff_Date<DATEADD(hour,-@RSDiffHours,@RSBackupNow)) THEN 'Local differential missing or older than threshold'
         ELSE 'Local history meets configured thresholds' END AS Reason
    FROM B
), A AS (
    SELECT *, CASE WHEN Reason='Local history meets configured thresholds' THEN 'OK'
                   WHEN state_desc<>'ONLINE' OR group_database_id IS NOT NULL OR @RSLocalHistoryAuthoritative=0 OR Reason='Backup timestamp later than local clock' THEN 'REVIEW'
                   ELSE 'WARNING' END AS Status FROM R
)
INSERT #RS34Findings SELECT 8,Status,Database_Name,CONCAT(Reason,'; local msdb only; full=',CONVERT(varchar(30),Full_Date,121),'; diff=',CONVERT(varchar(30),Diff_Date,121),'; log=',CONVERT(varchar(30),Log_Date,121),'; log age min=',DATEDIFF_BIG(minute,Log_Date,@RSBackupNow),'; log threshold min=',@RSLogMinutes,'; recovery=',recovery_model_desc) FROM A;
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
;WITH Q AS (
    SELECT r.session_id,DB_NAME(r.database_id) AS Database_Name,s.program_name,
           r.blocking_session_id,r.total_elapsed_time,r.cpu_time,r.logical_reads,r.wait_type,r.wait_time,r.command,
           r.open_transaction_count,CONVERT(varchar(18),r.query_hash,1) AS Query_Hash,
           CASE WHEN EXISTS (SELECT 1 FROM sys.dm_exec_requests x WHERE x.blocking_session_id=r.session_id) THEN 1 ELSE 0 END AS Is_Blocker,
           -- CDC candidate only; no dependency on optional CDC system tables.
           CASE WHEN r.command='WAITFOR' AND r.wait_type='WAITFOR'
                 AND s.program_name LIKE N'SQLAgent - TSQL JobStep (Job %'
                 AND EXISTS (SELECT 1 FROM sys.databases d
                             WHERE d.database_id=r.database_id AND d.is_cdc_enabled=1)
                THEN 1 ELSE 0 END AS CDC_Candidate
    FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id=r.session_id
    WHERE s.is_user_process=1 AND r.session_id<>@@SPID
      AND (r.blocking_session_id<>0 OR r.total_elapsed_time>300000 OR EXISTS (SELECT 1 FROM sys.dm_exec_requests x WHERE x.blocking_session_id=r.session_id))
), C AS (
    SELECT *, CASE WHEN blocking_session_id<>0 OR Is_Blocker=1 THEN 'WARNING'
          ELSE 'REVIEW' END AS Status FROM Q
)
INSERT #RS34Findings SELECT TOP (50) 12,Status,CONCAT('Session ',session_id),CONCAT('DB=',Database_Name,'; blocker=',blocking_session_id,'; is blocker=',Is_Blocker,'; elapsed ms=',total_elapsed_time,'; wait=',wait_type,'; command=',command,'; open transactions=',open_transaction_count,'; Possible CDC capture (verify job)=',CDC_Candidate,'; program=',program_name,'; query hash=',Query_Hash) FROM C ORDER BY CASE Status WHEN 'WARNING' THEN 0 WHEN 'REVIEW' THEN 1 ELSE 2 END,total_elapsed_time DESC;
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
-- Two metadata snapshots; no workload generation. Default interval is 30 seconds.
DECLARE @RSIO TABLE (database_id int,file_id int,file_guid uniqueidentifier,physical_name nvarchar(260),sample_ms bigint,reads bigint,writes bigint,read_stall bigint,write_stall bigint,PRIMARY KEY(database_id,file_id));
DECLARE @RSIOStart datetime2(7)=SYSUTCDATETIME();
INSERT @RSIO SELECT v.database_id,v.file_id,f.file_guid,f.physical_name,v.sample_ms,v.num_of_reads,v.num_of_writes,v.io_stall_read_ms,v.io_stall_write_ms
FROM sys.dm_io_virtual_file_stats(NULL,NULL) v JOIN sys.master_files f ON f.database_id=v.database_id AND f.file_id=v.file_id;
WAITFOR DELAY '00:00:30';
;WITH D AS (
    SELECT DB_NAME(v.database_id) AS Database_Name,f.name AS Logical_File,f.type_desc AS File_Type,f.physical_name,
           v.num_of_reads AS Total_Reads,v.num_of_writes AS Total_Writes,
           CAST(v.io_stall_read_ms*1.0/NULLIF(v.num_of_reads,0) AS decimal(19,2)) AS Historical_Read_MS,
           CAST(v.io_stall_write_ms*1.0/NULLIF(v.num_of_writes,0) AS decimal(19,2)) AS Historical_Write_MS,
           CASE WHEN b.database_id IS NOT NULL AND v.sample_ms>b.sample_ms AND f.physical_name=b.physical_name
                     AND (f.file_guid=b.file_guid OR (f.file_guid IS NULL AND b.file_guid IS NULL))
                     AND v.num_of_reads>=b.reads AND v.num_of_writes>=b.writes AND v.io_stall_read_ms>=b.read_stall AND v.io_stall_write_ms>=b.write_stall THEN 1 ELSE 0 END AS ValidSample,
           v.num_of_reads-b.reads AS DeltaReads,v.num_of_writes-b.writes AS DeltaWrites,
           v.io_stall_read_ms-b.read_stall AS DeltaReadStall,v.io_stall_write_ms-b.write_stall AS DeltaWriteStall
    FROM sys.dm_io_virtual_file_stats(NULL,NULL) v JOIN sys.master_files f ON f.database_id=v.database_id AND f.file_id=v.file_id
    LEFT JOIN @RSIO b ON b.database_id=v.database_id AND b.file_id=v.file_id
), M AS (
    SELECT *, CASE WHEN ValidSample=1 THEN CAST(DeltaReadStall*1.0/NULLIF(DeltaReads,0) AS decimal(19,2)) END AS Current_Read_MS,
              CASE WHEN ValidSample=1 THEN CAST(DeltaWriteStall*1.0/NULLIF(DeltaWrites,0) AS decimal(19,2)) END AS Current_Write_MS FROM D
), I AS (
    SELECT *, CASE WHEN ValidSample=0 THEN 'REVIEW'
         WHEN (DeltaReads>=10 AND Current_Read_MS>30) OR (DeltaWrites>=10 AND Current_Write_MS>30) THEN 'WARNING'
         WHEN (Total_Reads>=100 AND Historical_Read_MS>30 AND DeltaReads<10) OR (Total_Writes>=100 AND Historical_Write_MS>30 AND DeltaWrites<10) THEN 'REVIEW'
         WHEN DeltaReads<10 AND DeltaWrites<10 THEN 'INFO' ELSE 'OK' END AS Status FROM M
)
INSERT #RS34Findings SELECT 18,Status,CONCAT(Database_Name,'/',Logical_File),CONCAT('Type=',File_Type,'; current read ms=',Current_Read_MS,'; current write ms=',Current_Write_MS,'; interval reads=',CASE WHEN ValidSample=1 THEN DeltaReads END,'; interval writes=',CASE WHEN ValidSample=1 THEN DeltaWrites END,'; historical read ms=',Historical_Read_MS,'; historical write ms=',Historical_Write_MS,'; valid sample=',ValidSample,'; approx seconds=',DATEDIFF(second,@RSIOStart,SYSUTCDATETIME()),'; min 10 operations per direction for current warning') FROM I;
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
