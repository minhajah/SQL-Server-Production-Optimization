/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 55-Daily-Health-Export.sql
Purpose : Single-grid daily health export for Excel
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validate history and DMV overhead
Frequency: Daily (Proposed)
Revision : 3.0-H - V8 release candidate; 106 columns; 35 daily checks
Export   : Disable SSMS Add server name/login name to results.
           [Server Name] is supplied by SQL (instance identity, not SSMS alias).
           Export_Schema 55-v3.0-dev; NOT compatible with locked V7 daily coverage.
============================================================
*/

USE master;

SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

DECLARE @ExportStartedUTC datetime2(7) = SYSUTCDATETIME();
DECLARE @ExportRunID uniqueidentifier = NEWID();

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
    SELECT 2, CASE WHEN status_desc='Running' THEN 'OK' WHEN status_desc IS NULL OR startup_type_desc IS NULL THEN 'REVIEW' WHEN startup_type_desc='Automatic' THEN 'WARNING' ELSE 'REVIEW' END, servicename, CONCAT(status_desc,'; startup=',startup_type_desc) FROM sys.dm_server_services;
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
    SELECT 4, CASE
        WHEN d.is_suspended = 1 OR r.connected_state_desc = 'DISCONNECTED'
          OR d.synchronization_state_desc = 'NOT SYNCHRONIZING'
          OR d.database_state_desc IN ('SUSPECT','RECOVERY_PENDING','EMERGENCY') THEN 'CRITICAL'
        WHEN r.role_desc IS NULL OR r.role_desc = 'RESOLVING'
          OR d.synchronization_health_desc IS NULL OR d.synchronization_state_desc IS NULL THEN 'REVIEW'
        WHEN d.synchronization_health_desc <> 'HEALTHY'
          OR (a.availability_mode_desc = 'SYNCHRONOUS_COMMIT' AND r.role_desc = 'SECONDARY' AND d.synchronization_state_desc <> 'SYNCHRONIZED')
          OR d.log_send_queue_size > 1048576 OR d.redo_queue_size > 1048576 THEN 'WARNING'
        ELSE 'OK' END, CONCAT(g.name,'/',c.database_name,'/',a.replica_server_name), CONCAT('Role=',r.role_desc,'; sync=',d.synchronization_state_desc,'; mode=',a.availability_mode_desc,'; send KB=',d.log_send_queue_size,'; redo KB=',d.redo_queue_size,'; local=',d.is_local,
        '; issue=',CASE WHEN d.is_suspended=1 THEN 'DATA_SUSPENDED'
        WHEN r.connected_state_desc='DISCONNECTED' THEN 'REPLICA_DISCONNECTED'
        WHEN d.database_state_desc IN ('SUSPECT','RECOVERY_PENDING','EMERGENCY') THEN 'DATABASE_STATE'
        WHEN d.synchronization_state_desc='NOT SYNCHRONIZING' THEN 'NOT_SYNCHRONIZING'
        WHEN r.role_desc IS NULL OR r.role_desc='RESOLVING' OR d.synchronization_health_desc IS NULL OR d.synchronization_state_desc IS NULL THEN 'STATE_UNCERTAIN'
        WHEN d.log_send_queue_size>1048576 THEN 'SEND_QUEUE'
        WHEN d.redo_queue_size>1048576 THEN 'REDO_QUEUE'
        WHEN d.synchronization_health_desc<>'HEALTHY' OR (a.availability_mode_desc='SYNCHRONOUS_COMMIT' AND r.role_desc='SECONDARY' AND d.synchronization_state_desc<>'SYNCHRONIZED') THEN 'SYNC_HEALTH'
        ELSE 'HEALTHY' END,'; connected=',COALESCE(r.connected_state_desc,'UNKNOWN'),'; suspended=',d.is_suspended,'; suspend reason=',d.suspend_reason_desc,
        '; health=',d.synchronization_health_desc,'; DB state=',d.database_state_desc,
        '; send KB/s=',d.log_send_rate,'; redo KB/s=',d.redo_rate,
        '; send ETA sec=',CONVERT(decimal(19,1),d.log_send_queue_size*1.0/NULLIF(d.log_send_rate,0)),
        '; redo ETA sec=',CONVERT(decimal(19,1),d.redo_queue_size*1.0/NULLIF(d.redo_rate,0)),
        '; last error=',r.last_connect_error_number,'; last error local time=',CONVERT(varchar(30),r.last_connect_error_timestamp,121))
    FROM sys.dm_hadr_database_replica_states d
    JOIN sys.availability_groups g ON g.group_id=d.group_id
    JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id AND c.group_id=d.group_id
    JOIN sys.availability_replicas a ON a.replica_id=d.replica_id AND a.group_id=d.group_id
    LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id;
    INSERT #RS34Findings
    SELECT 4, 'CRITICAL', CONCAT(g.name,'/<replica>/',a.replica_server_name),
        CONCAT('Role=',r.role_desc,'; sync=; mode=',a.availability_mode_desc,'; send KB=; redo KB=; local=',r.is_local,
               '; issue=REPLICA_DISCONNECTED; connected=DISCONNECTED; last error=',r.last_connect_error_number,
               '; last error local time=',CONVERT(varchar(30),r.last_connect_error_timestamp,121))
    FROM sys.dm_hadr_availability_replica_states r
    JOIN sys.availability_groups g ON g.group_id=r.group_id
    JOIN sys.availability_replicas a ON a.group_id=r.group_id AND a.replica_id=r.replica_id
    WHERE r.connected_state_desc='DISCONNECTED'
      AND NOT EXISTS (SELECT 1 FROM sys.dm_hadr_database_replica_states d WHERE d.group_id=r.group_id AND d.replica_id=r.replica_id);

    INSERT #RS34Findings
    SELECT 4,'REVIEW',CONCAT(g.name,'/',c.database_name,'/',a.replica_server_name),
      CONCAT('Role=',COALESCE(r.role_desc,'UNKNOWN'),'; sync=; mode=',a.availability_mode_desc,
      '; send KB=; redo KB=; local=',r.is_local,'; issue=MISSING_RUNTIME_EVIDENCE; connected=',COALESCE(r.connected_state_desc,'UNKNOWN'))
    FROM sys.availability_groups g
    JOIN sys.availability_databases_cluster c ON c.group_id=g.group_id
    JOIN sys.availability_replicas a ON a.group_id=g.group_id
    JOIN sys.dm_hadr_availability_replica_states r ON r.group_id=a.group_id AND r.replica_id=a.replica_id
    WHERE a.availability_mode_desc<>'CONFIGURATION_ONLY'
      AND NOT EXISTS (SELECT 1 FROM sys.dm_hadr_database_replica_states d WHERE d.group_id=g.group_id AND d.replica_id=a.replica_id AND d.group_database_id=c.group_database_id);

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
    SELECT DISTINCT 5, CASE WHEN v.available_bytes IS NULL OR v.total_bytes IS NULL OR v.total_bytes<=0 OR v.available_bytes<0 OR v.available_bytes>v.total_bytes THEN 'REVIEW' WHEN 100.0*v.available_bytes/NULLIF(v.total_bytes,0)<10 THEN 'CRITICAL' WHEN 100.0*v.available_bytes/NULLIF(v.total_bytes,0)<20 OR v.available_bytes<1073741824 THEN 'WARNING' ELSE 'OK' END,COALESCE(NULLIF(v.volume_mount_point,''),CONCAT(DB_NAME(f.database_id),' / ',f.name)),CONCAT('Free GB=',CAST(v.available_bytes/1073741824.0 AS decimal(19,2)),'; free %=',CAST(v.available_bytes*100.0/NULLIF(v.total_bytes,0) AS decimal(9,2))) FROM sys.master_files f OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v WHERE f.state=0 AND f.type IN (0,1);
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
        CASE WHEN l.UsedPct IS NULL OR l.UsedPct<0 OR l.UsedPct>100 OR l.LogSizeMB IS NULL OR l.LogSizeMB<=0 OR d.database_id IS NULL THEN 'REVIEW'
             WHEN l.UsedPct >= 95 AND (d.log_reuse_wait_desc IS NULL OR d.log_reuse_wait_desc <> 'NOTHING' OR ISNULL(g.GrowableFiles,0)=0) THEN 'CRITICAL'
             WHEN l.UsedPct >= 90 THEN 'WARNING' ELSE 'INFO' END AS Status
    FROM @RS34Log l LEFT JOIN sys.databases d ON d.name=l.DatabaseName
    OUTER APPLY (
        SELECT SUM(CASE WHEN f.growth>0 AND (CASE WHEN f.max_size=-1 THEN 268435456 ELSE f.max_size END)>f.size
                         AND v.available_bytes >= x.NextGrowthBytes
                         AND (CONVERT(bigint,CASE WHEN f.max_size=-1 THEN 268435456 ELSE f.max_size END)-f.size)*8192 >= x.NextGrowthBytes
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
    LEFT JOIN sys.database_recovery_status drs ON drs.database_id=d.database_id
    OUTER APPLY (SELECT
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='D'
           AND ISNULL(bs.is_damaged,0)=0
           AND bs.database_guid=drs.database_guid
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Full_Date,
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='I'
           AND ISNULL(bs.is_damaged,0)=0
           AND bs.database_guid=drs.database_guid
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Diff_Date,
        (SELECT MAX(bs.backup_finish_date) FROM msdb.dbo.backupset bs
         WHERE bs.database_name=d.name AND bs.type='L'
           AND ISNULL(bs.is_damaged,0)=0
           AND bs.database_guid=drs.database_guid
           AND bs.backup_finish_date>=DATEADD(day,-30,@RSBackupNow)) AS Log_Date) b
    WHERE d.database_id<>2 AND d.source_database_id IS NULL
), R AS (
    SELECT *, CASE WHEN state_desc<>'ONLINE' THEN 'Database not online'
         WHEN group_database_id IS NOT NULL THEN 'AG: reconcile replica and PPDM history'
         WHEN Full_Date IS NULL THEN 'No matching undamaged local full history in 30 days (check database identity and backup platform)'
         WHEN Full_Date> @RSBackupNow OR Log_Date>@RSBackupNow OR Diff_Date>@RSBackupNow THEN 'Backup timestamp later than local clock'
         WHEN Full_Date<DATEADD(day,-@RSFullDays,@RSBackupNow) THEN 'Local full older than threshold'
         WHEN recovery_model_desc IN ('FULL','BULK_LOGGED') AND Log_Date IS NULL THEN 'No local log history in 30 days'
         WHEN recovery_model_desc IN ('FULL','BULK_LOGGED') AND Log_Date<DATEADD(minute,-@RSLogMinutes,@RSBackupNow) THEN 'Local log older than threshold'
         WHEN @RSRequireDiff=1 AND (Diff_Date IS NULL OR Diff_Date<DATEADD(hour,-@RSDiffHours,@RSBackupNow)) THEN 'Local differential missing or older than threshold'
         ELSE 'Matching local history meets example thresholds' END AS Reason
    FROM B
), A AS (
    SELECT *, CASE WHEN Reason='Matching local history meets example thresholds' THEN 'OK'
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
DECLARE @EAgentNow datetime2(0)=SYSDATETIME();
;WITH H AS (
 SELECT j.name, h.run_status,h.run_date,h.run_time,h.message,
 TRY_CONVERT(datetime2(0), CONCAT(STUFF(STUFF(CONVERT(char(8),h.run_date),5,0,'-'),8,0,'-'),' ',
 STUFF(STUFF(RIGHT('000000'+CONVERT(varchar(6),h.run_time),6),3,0,':'),6,0,':'))) AS RunAt
 FROM msdb.dbo.sysjobhistory h JOIN msdb.dbo.sysjobs j ON j.job_id=h.job_id
 WHERE h.step_id=0 AND h.run_status IN (0,3)
 AND h.run_date>=CONVERT(int,CONVERT(char(8),DATEADD(day,-1,@EAgentNow),112))
), S AS (
 SELECT j.name, MIN(x.NextAt) AS NextAt
 FROM msdb.dbo.sysjobs j JOIN msdb.dbo.sysjobschedules js ON j.job_id=js.job_id
 JOIN msdb.dbo.sysschedules sc ON sc.schedule_id=js.schedule_id
 CROSS APPLY (SELECT TRY_CONVERT(datetime2(0), CONCAT(STUFF(STUFF(CONVERT(char(8),js.next_run_date),5,0,'-'),8,0,'-'),' ',
 STUFF(STUFF(RIGHT('000000'+CONVERT(varchar(6),js.next_run_time),6),3,0,':'),6,0,':'))) AS NextAt) x
 WHERE j.enabled=1 AND sc.enabled=1 AND sc.freq_type IN (4,8,16,32)
 AND sc.active_start_date<=CONVERT(int,CONVERT(char(8),@EAgentNow,112))
 AND sc.active_end_date>=CONVERT(int,CONVERT(char(8),@EAgentNow,112))
 GROUP BY j.name
), F AS (
 SELECT 'WARNING' AS Status, name AS Item, CONCAT(CASE run_status WHEN 0 THEN 'Failed' ELSE 'Canceled' END,
 '; run local=',CONVERT(varchar(30),RunAt,121),'; message=',LEFT(message,1500)) AS Finding
 FROM H WHERE RunAt BETWEEN DATEADD(hour,-24,@EAgentNow) AND @EAgentNow
 UNION ALL
 SELECT 'REVIEW',name,CONCAT('Cached next run local=',CONVERT(varchar(30),NextAt,121),'; more than 60 minutes past; verify Agent, schedule refresh, history and running activity; not proof of missed run')
 FROM S WHERE NextAt<DATEADD(minute,-60,@EAgentNow)
 UNION ALL SELECT 'REVIEW','Job metadata visibility','Non-sysadmin: verify visibility of all jobs, schedules and history' WHERE ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
 UNION ALL SELECT 'INFO','Coverage','Only retained failure/cancel outcomes and stale cached recurring schedules assessed; no guarantee all expected runs occurred'
)
INSERT #RS34Findings SELECT 9,Status,Item,Finding FROM F;
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (9,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 10: CPU Scheduler Pressure
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 10, CASE WHEN COUNT(*)=0 THEN 'REVIEW' WHEN SUM(CONVERT(bigint,runnable_tasks_count))>COUNT(*) THEN 'WARNING' ELSE 'INFO' END,'Visible schedulers',CONCAT('Runnable tasks=',SUM(CONVERT(bigint,runnable_tasks_count)),'; schedulers=',COUNT(*),'; current workers=',SUM(CONVERT(bigint,current_workers_count)),'; instantaneous sample, not CPU percentage') FROM sys.dm_os_schedulers WHERE status='VISIBLE ONLINE';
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
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=11 AND Item='Memory grants pending') INSERT #RS34Findings VALUES (11,'REVIEW','Coverage','Memory Grants Pending counter unavailable');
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
DECLARE @D12MaxRows int=50, @D12AgeMinutes int=30;
DECLARE @D12Results TABLE (Check_ID int,Status varchar(12),Item nvarchar(512),Finding nvarchar(4000),CandidateRows bigint);
;WITH B AS (
 SELECT blocking_session_id AS session_id,COUNT_BIG(*) AS BlockedRequests
 FROM sys.dm_exec_requests WHERE blocking_session_id>0 AND session_id<>@@SPID GROUP BY blocking_session_id
), T AS (
 SELECT st.session_id,MIN(a.transaction_begin_time) AS OldestTran
 FROM sys.dm_tran_session_transactions st JOIN sys.dm_tran_active_transactions a ON a.transaction_id=st.transaction_id
 WHERE st.is_user_transaction=1 AND a.transaction_state IN (2,4,5) GROUP BY st.session_id
), Q AS (
 SELECT s.session_id,DB_NAME(COALESCE(r.database_id,s.database_id)) AS Database_Name,s.program_name,
 COALESCE(r.blocking_session_id,0) AS blocking_session_id,r.total_elapsed_time,r.wait_type,r.command,
 s.open_transaction_count,CONVERT(varchar(18),r.query_hash,1) AS Query_Hash,
 CASE WHEN b.session_id IS NOT NULL THEN 1 ELSE 0 END AS Is_Blocker,
 COALESCE(b.BlockedRequests,0) AS BlockedRequests,s.status AS SessionState,t.OldestTran,
 CASE WHEN r.command='WAITFOR' AND r.wait_type='WAITFOR' AND s.program_name LIKE N'SQLAgent - TSQL JobStep (Job %'
 AND EXISTS (SELECT 1 FROM sys.databases d WHERE d.database_id=r.database_id AND d.is_cdc_enabled=1) THEN 1 ELSE 0 END AS CDC_Candidate
 FROM sys.dm_exec_sessions s LEFT JOIN sys.dm_exec_requests r ON r.session_id=s.session_id
 LEFT JOIN B b ON b.session_id=s.session_id LEFT JOIN T t ON t.session_id=s.session_id
 WHERE s.is_user_process=1 AND s.session_id<>@@SPID AND (b.session_id IS NOT NULL OR r.blocking_session_id<>0 OR r.total_elapsed_time>300000 OR t.OldestTran<=DATEADD(minute,-@D12AgeMinutes,GETDATE()))
), C AS (
 SELECT *,CASE WHEN Is_Blocker=1 OR blocking_session_id<>0 THEN 'WARNING' ELSE 'REVIEW' END AS Status,
 COUNT_BIG(*) OVER() AS CandidateRows FROM Q
)
INSERT @D12Results SELECT TOP (@D12MaxRows) 12,Status,CONCAT('Session ',session_id),CONCAT('DB=',Database_Name,'; blocker=',blocking_session_id,'; is blocker=',Is_Blocker,'; elapsed ms=',total_elapsed_time,'; wait=',wait_type,'; command=',command,'; open transactions=',open_transaction_count,'; Possible CDC capture (verify job)=',CDC_Candidate,'; program=',program_name,'; query hash=',Query_Hash,'; session state=',SessionState,'; blocked requests=',BlockedRequests,'; oldest user transaction local=',CONVERT(varchar(30),OldestTran,121),'; candidate rows=',CandidateRows,'; output cap=',@D12MaxRows,'; snapshot only'),CandidateRows FROM C
ORDER BY Is_Blocker DESC,CASE Status WHEN 'WARNING' THEN 0 ELSE 1 END,total_elapsed_time DESC,session_id;
INSERT #RS34Findings SELECT Check_ID,Status,Item,Finding FROM @D12Results;
IF EXISTS (SELECT 1 FROM @D12Results WHERE CandidateRows>@D12MaxRows)
 INSERT #RS34Findings VALUES (12,'REVIEW','Coverage','Candidate rows exceed output cap; run diagnostic 36 for details');
IF ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER STATE'),0)=0 AND ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER PERFORMANCE STATE'),0)=0 AND ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)=0
 INSERT #RS34Findings VALUES (12,'REVIEW','Coverage','Full server visibility not established');
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=12) INSERT #RS34Findings VALUES (12,'OK','Coverage','No matching requests or long user transactions at sample time');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (12,'ERROR',CASE WHEN ERROR_NUMBER()=1222 THEN 'Lock timeout - collection incomplete' ELSE 'Check failed' END,CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

------------------------------------------------------------
-- SECTION 13: TempDB Utilization
------------------------------------------------------------

BEGIN TRY
;WITH T AS (
 SELECT CASE WHEN COUNT_BIG(*)=COUNT_BIG(total_page_count) THEN SUM(CONVERT(bigint,total_page_count)) END AS total_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(unallocated_extent_page_count) THEN SUM(CONVERT(bigint,unallocated_extent_page_count)) END AS free_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(version_store_reserved_page_count) THEN SUM(CONVERT(bigint,version_store_reserved_page_count)) END AS version_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(internal_object_reserved_page_count) THEN SUM(CONVERT(bigint,internal_object_reserved_page_count)) END AS internal_pages,
 CASE WHEN COUNT_BIG(*)=COUNT_BIG(user_object_reserved_page_count) THEN SUM(CONVERT(bigint,user_object_reserved_page_count)) END AS user_pages
 FROM tempdb.sys.dm_db_file_space_usage
), U AS (
 SELECT *,100.0*(total_pages-free_pages)/NULLIF(total_pages,0) AS used_pct FROM T
), A AS (
 SELECT *,CASE WHEN total_pages IS NULL OR total_pages<=0 OR free_pages IS NULL OR free_pages<0 OR free_pages>total_pages THEN 'REVIEW'
 WHEN used_pct>=95 AND free_pages/128.0<512 THEN 'CRITICAL'
 WHEN used_pct>=90 AND free_pages/128.0<1024 THEN 'WARNING'
 WHEN version_pages IS NULL OR internal_pages IS NULL OR user_pages IS NULL THEN 'REVIEW'
 WHEN used_pct>=90 THEN 'REVIEW' ELSE 'INFO' END AS Status FROM U
)
INSERT #RS34Findings SELECT 14,Status,'tempdb',CONCAT('Data MB=',total_pages/128.0,'; unallocated MB=',free_pages/128.0,'; version store MB=',version_pages/128.0,'; internal MB=',internal_pages/128.0,'; user MB=',user_pages/128.0,'; allocated used %=',CAST(used_pct AS decimal(9,2)),'; current allocation only; check 07 for log and 41 for growth') FROM A;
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
-- SECTION 15: OS Uptime Assessment (Check ID 27)
------------------------------------------------------------

BEGIN TRY
    DECLARE @RSUptimeInfoDays int = 35;
    DECLARE @RSUptimeWarningDays int = 45;
    DECLARE @RSUptimeCriticalDays int = 90;
    DECLARE @RSUptimeCaptureUTC datetime2(7) = SYSUTCDATETIME();

    IF NOT (@RSUptimeInfoDays > 0 AND @RSUptimeInfoDays < @RSUptimeWarningDays
        AND @RSUptimeWarningDays < @RSUptimeCriticalDays)
        THROW 50027, 'Invalid OS uptime thresholds: require 0 < INFO < WARNING < CRITICAL.', 1;

    INSERT #RS34Findings (Check_ID, Status, Item, Finding)
    SELECT 27,
        CASE
        WHEN ms_ticks IS NULL OR ms_ticks < 0 THEN 'REVIEW'
        WHEN ms_ticks >= CONVERT(bigint, @RSUptimeCriticalDays) * 86400000 THEN 'CRITICAL'
        WHEN ms_ticks >= CONVERT(bigint, @RSUptimeWarningDays) * 86400000 THEN 'WARNING'
        WHEN ms_ticks >= CONVERT(bigint, @RSUptimeInfoDays) * 86400000 THEN 'INFO'
        ELSE 'OK'
    END,
        'Windows uptime',
        CONCAT('Host=', CONVERT(nvarchar(128), SERVERPROPERTY('ComputerNamePhysicalNetBIOS')),
            '; Windows uptime days=', CAST(ms_ticks / 86400000.0 AS decimal(19,2)),
            '; estimated Windows start UTC=', CONVERT(varchar(30), DATEADD(SECOND, -CONVERT(int, (ms_ticks / 1000) % 86400),
        DATEADD(DAY, -CONVERT(int, ms_ticks / 86400000), @RSUptimeCaptureUTC)), 121),
            '; SQL uptime days=', CAST((ms_ticks - sqlserver_start_time_ms_ticks) / 86400000.0 AS decimal(19,2)),
            '; SQL start local=', CONVERT(varchar(30), sqlserver_start_time, 121),
            '; thresholds days INFO/WARNING/CRITICAL=', @RSUptimeInfoDays, '/', @RSUptimeWarningDays, '/', @RSUptimeCriticalDays,
            '; pending reboot not checked; verify patch status with Infrastructure')
    FROM sys.dm_os_sys_info;

    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=27)
        INSERT #RS34Findings VALUES (27,'REVIEW','Coverage','No OS uptime rows returned');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (27,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 16: Maintenance Coverage (Check ID 39)
------------------------------------------------------------
BEGIN TRY
DECLARE @RSIndexDays int=8, @RSStatsDays int=8, @RSIntegrityDays int=8,
        @RSCleanupDays int=35, @RSLogCycleDays int=35;
;WITH Categories AS
(
    SELECT Category, MaxAgeDays FROM (VALUES
        ('Index maintenance', @RSIndexDays),
        ('Statistics maintenance', @RSStatsDays),
        ('Integrity check', @RSIntegrityDays),
        ('History cleanup', @RSCleanupDays),
        ('Error log cycling', @RSLogCycleDays)
    ) v(Category, MaxAgeDays)
), Candidates AS
(
    SELECT c.Category, c.MaxAgeDays, j.job_id, j.name, j.enabled,
           CASE WHEN EXISTS
           (SELECT 1 FROM msdb.dbo.sysjobschedules js
            JOIN msdb.dbo.sysschedules sc ON sc.schedule_id=js.schedule_id
            WHERE js.job_id=j.job_id AND sc.enabled=1
              AND sc.active_start_date <= CONVERT(int,CONVERT(char(8),GETDATE(),112))
              AND sc.active_end_date >= CONVERT(int,CONVERT(char(8),GETDATE(),112)))
           THEN 1 ELSE 0 END AS HasEnabledSchedule,
           h.run_status AS LastOutcome,
           ok.LastSuccess
    FROM Categories c CROSS JOIN msdb.dbo.sysjobs j
    OUTER APPLY (SELECT TOP (1) run_status FROM msdb.dbo.sysjobhistory h
                 WHERE h.job_id=j.job_id AND h.step_id=0 ORDER BY h.instance_id DESC) h
    OUTER APPLY (SELECT TOP (1)
        TRY_CONVERT(datetime2(0), CONCAT(STUFF(STUFF(CONVERT(char(8),run_date),5,0,'-'),8,0,'-'),' ',
          STUFF(STUFF(RIGHT('000000'+CONVERT(varchar(6),run_time),6),3,0,':'),6,0,':'))) AS LastSuccess
        FROM msdb.dbo.sysjobhistory h WHERE h.job_id=j.job_id AND h.step_id=0 AND h.run_status=1
        ORDER BY h.instance_id DESC) ok
    WHERE EXISTS (SELECT 1 FROM msdb.dbo.sysjobsteps s WHERE s.job_id=j.job_id AND
        ((c.Category='Index maintenance' AND (s.command LIKE '%IndexOptimize%' OR s.command LIKE '%ALTER%INDEX%' OR s.command LIKE '%DBCC%DBREINDEX%'))
        OR (c.Category='Statistics maintenance' AND (s.command LIKE '%UPDATE%STATISTICS%' OR s.command LIKE '%sp_updatestats%' OR (s.command LIKE '%IndexOptimize%' AND s.command LIKE '%UpdateStatistics%')))
        OR (c.Category='Integrity check' AND (s.command LIKE '%DatabaseIntegrityCheck%' OR s.command LIKE '%DBCC%CHECKDB%'))
        OR (c.Category='History cleanup' AND (s.command LIKE '%sp_delete_backuphistory%' OR s.command LIKE '%sp_purge_jobhistory%' OR s.command LIKE '%CommandLog%DELETE%'))
        OR (c.Category='Error log cycling' AND (s.command LIKE '%sp_cycle_errorlog%' OR s.command LIKE '%sp_cycle_agent_errorlog%'))))
), Coverage AS
(
    SELECT c.Category, c.MaxAgeDays, SUM(CASE WHEN j.job_id IS NOT NULL THEN 1 ELSE 0 END) AS CandidateCount,
           SUM(CASE WHEN j.enabled=1 THEN 1 ELSE 0 END) AS EnabledCount,
           SUM(CASE WHEN j.enabled=1 AND j.HasEnabledSchedule=1 THEN 1 ELSE 0 END) AS ScheduledCount,
           SUM(CASE WHEN j.enabled=1 AND j.LastSuccess>=DATEADD(day,-c.MaxAgeDays,GETDATE()) THEN 1 ELSE 0 END) AS RecentCount,
           SUM(CASE WHEN j.enabled=1 AND j.LastOutcome=0 THEN 1 ELSE 0 END) AS FailedCount
    FROM Categories c LEFT JOIN Candidates j ON j.Category=c.Category
    GROUP BY c.Category,c.MaxAgeDays
), Findings AS
(
    SELECT CASE WHEN CandidateCount=0 OR EnabledCount=0 OR ScheduledCount=0 OR RecentCount=0 OR FailedCount>0 OR RecentCount<EnabledCount THEN 'REVIEW' ELSE 'INFO' END AS Status,
           CONVERT(nvarchar(512),Category) AS Item,
           CONVERT(nvarchar(4000),CONCAT('Candidate jobs=',CandidateCount,'; enabled=',EnabledCount,
                '; enabled schedule=',ScheduledCount,'; recent successful job outcomes=',RecentCount,
                '; latest failed outcomes=',FailedCount,'; example age limit days=',MaxAgeDays,
                '; job-step text heuristic only; verify actual scope, schedule, external maintenance and AG role')) AS Finding
    FROM Coverage
    UNION ALL
    SELECT 'REVIEW', N'Job metadata visibility', N'Non-sysadmin monitoring login: confirm visibility of all jobs, steps, schedules and history.'
    WHERE ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
    UNION ALL
    SELECT CASE WHEN x.LastGood IS NULL OR x.LastGood<=CONVERT(datetime2,'19000101',112) OR x.LastGood<DATEADD(day,-@RSIntegrityDays,GETDATE()) THEN 'REVIEW' ELSE 'INFO' END,
           CONVERT(nvarchar(512),CONCAT('CHECKDB / ',d.name)),
           CONVERT(nvarchar(4000),CONCAT('Last good CHECKDB=',COALESCE(CONVERT(varchar(30),x.LastGood,121),'unknown'),
              '; example age limit days=',@RSIntegrityDays,'; AG property reflects primary; verify offloaded checks and required coverage'))
    FROM sys.databases d CROSS APPLY (SELECT TRY_CONVERT(datetime2(0),DATABASEPROPERTYEX(d.name,'LastGoodCheckDbTime')) AS LastGood) x
    WHERE d.state=0 AND d.database_id<>2 AND d.source_database_id IS NULL
)
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 39,Status,Item,Finding FROM Findings;
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (39,'ERROR','Maintenance coverage collection failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- Check ID 40: Database Corruption Assessment
------------------------------------------------------------
BEGIN TRY
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 40,q.Status,q.Item,q.Finding FROM (
SELECT CASE WHEN event_type IN (1,2,3) THEN 'CRITICAL' ELSE 'REVIEW' END AS Status,
 CONCAT(DB_NAME(database_id),' / ',file_id,':',page_id) AS Item,
 CONCAT('Suspect page event=',event_type,'; errors=',error_count,'; last update=',last_update_date,'; verify current state and repair history') AS Finding
FROM msdb.dbo.suspect_pages
UNION ALL SELECT 'INFO','Suspect pages','No retained suspect page rows; not proof of integrity' WHERE NOT EXISTS (SELECT 1 FROM msdb.dbo.suspect_pages)
) q;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=40) INSERT #RS34Findings VALUES (40,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (40,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- Check ID 41: Database File Growth Assessment
------------------------------------------------------------
BEGIN TRY
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 41,q.Status,q.Item,q.Finding FROM (
SELECT CASE WHEN f.growth=0 OR f.max_size=0 OR h.RemainingBytes<=0 THEN 'REVIEW'
 WHEN v.available_bytes IS NULL OR v.available_bytes<0 OR h.RemainingBytes IS NULL THEN 'REVIEW'
 WHEN v.available_bytes<1073741824 OR v.available_bytes<x.NextGrowthBytes OR h.RemainingBytes<x.NextGrowthBytes THEN 'WARNING'
 WHEN h.RemainingBytes<1073741824 THEN 'REVIEW' ELSE 'INFO' END AS Status,
 CONCAT(DB_NAME(f.database_id),' / ',f.name) AS Item,
 CONCAT('Type=',f.type_desc,'; allocated MB=',f.size/128.0,'; max pages=',f.max_size,'; growth=',f.growth,'; percent growth=',f.is_percent_growth,'; volume free MB=',v.available_bytes/1048576.0,'; restrictions may be intentional; remaining configured or engine growth MB=',h.RemainingBytes/1048576.0,'; estimated next growth MB=',x.NextGrowthBytes/1048576.0,'; shared volume capacity not additive; internal free space not measured') AS Finding
FROM (
 SELECT database_id,file_id,name,type,type_desc,size,max_size,growth,is_percent_growth,state FROM sys.master_files WHERE database_id<>2
 UNION ALL
 SELECT 2,file_id,name,type,type_desc,size,max_size,growth,is_percent_growth,state FROM tempdb.sys.database_files
) f JOIN sys.databases d ON d.database_id=f.database_id
OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v
CROSS APPLY (SELECT CASE WHEN f.is_percent_growth=1 THEN CEILING(CONVERT(decimal(28,4),f.size)*f.growth/100.0/8)*65536 ELSE CONVERT(bigint,f.growth)*8192 END AS NextGrowthBytes) x
CROSS APPLY (SELECT (CASE WHEN f.max_size=0 OR f.growth=0 THEN CONVERT(bigint,f.size) WHEN f.max_size=-1 AND f.type=1 THEN CONVERT(bigint,268435456) WHEN f.max_size=-1 AND f.type=0 THEN CONVERT(bigint,2147483647) ELSE CONVERT(bigint,f.max_size) END-CONVERT(bigint,f.size))*8192 AS RemainingBytes) h
WHERE f.type IN (0,1) AND f.state=0 AND d.state=0 AND d.is_read_only=0 AND d.source_database_id IS NULL
) q;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=41) INSERT #RS34Findings VALUES (41,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (41,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- Check ID 42: SQL Error Log Assessment
------------------------------------------------------------
BEGIN TRY
DECLARE @RS42Inventory TABLE (ArchiveNumber int, LogDate datetime, LogSizeBytes bigint);
INSERT @RS42Inventory EXEC master.sys.sp_enumerrorlogs @p1=1;
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 42,q.Status,q.Item,q.Finding FROM (
SELECT CASE WHEN LogSizeBytes IS NULL OR LogSizeBytes<0 THEN 'REVIEW' WHEN LogSizeBytes>=10737418240 THEN 'CRITICAL' WHEN LogSizeBytes>=104857600 THEN 'WARNING' ELSE 'INFO' END AS Status,
 CONCAT('SQL error log archive ',ArchiveNumber) AS Item,
 CONCAT('Size bytes=',LogSizeBytes,'; log date=',LogDate,'; metadata only; verify retention and disk headroom') AS Finding
FROM @RS42Inventory
) q;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=42) INSERT #RS34Findings VALUES (42,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (42,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- Check ID 48: Query Store Assessment
------------------------------------------------------------
BEGIN TRY
DECLARE @RS48 TABLE (Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
DECLARE @RS48Db sysname, @RS48Sql nvarchar(max);
DECLARE RS48Cursor CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases WHERE database_id>4 AND state=0 AND source_database_id IS NULL AND is_read_only=0 AND ISNULL(sys.fn_hadr_is_primary_replica(name),1)=1;
OPEN RS48Cursor;
FETCH NEXT FROM RS48Cursor INTO @RS48Db;
WHILE @@FETCH_STATUS=0
BEGIN
 BEGIN TRY
  SET @RS48Sql=N'USE '+QUOTENAME(@RS48Db)+N'; SELECT CASE WHEN actual_state_desc=''ERROR'' THEN ''WARNING'' WHEN desired_state_desc=''READ_WRITE'' AND actual_state_desc<>''READ_WRITE'' THEN ''REVIEW'' WHEN max_storage_size_mb>0 AND current_storage_size_mb*100.0/max_storage_size_mb>=90 THEN ''REVIEW'' ELSE ''INFO'' END, DB_NAME(), CONCAT(''Desired='',desired_state_desc,''; actual='',actual_state_desc,''; readonly reason='',readonly_reason,''; used MB='',current_storage_size_mb,''; max MB='',max_storage_size_mb,''; verify policy'') FROM sys.database_query_store_options;';
  INSERT @RS48 EXEC sys.sp_executesql @RS48Sql;
 END TRY
 BEGIN CATCH
  INSERT @RS48 VALUES ('ERROR',@RS48Db,ERROR_MESSAGE());
 END CATCH;
 FETCH NEXT FROM RS48Cursor INTO @RS48Db;
END;
CLOSE RS48Cursor; DEALLOCATE RS48Cursor;
IF NOT EXISTS(SELECT 1 FROM @RS48) INSERT @RS48 VALUES ('REVIEW','Coverage','No eligible accessible primary/standalone user databases returned');
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 48,q.Status,q.Item,q.Finding FROM (
SELECT Status,Item,Finding FROM @RS48
) q;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=48) INSERT #RS34Findings VALUES (48,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (48,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- Check ID 53: Scheduled Job Duration Assessment
------------------------------------------------------------
BEGIN TRY
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 53,q.Status,q.Item,q.Finding FROM (
SELECT CASE WHEN DATEDIFF_BIG(minute,a.start_execution_date,GETDATE())>=120 THEN 'REVIEW' ELSE 'INFO' END AS Status,
 j.name AS Item,CONCAT('Running minutes=',DATEDIFF_BIG(minute,a.start_execution_date,GETDATE()),'; example review threshold=120; verify normal duration and overlap') AS Finding
FROM msdb.dbo.sysjobactivity a JOIN msdb.dbo.sysjobs j ON j.job_id=a.job_id
WHERE a.session_id=(SELECT MAX(session_id) FROM msdb.dbo.syssessions) AND a.start_execution_date IS NOT NULL AND a.stop_execution_date IS NULL
UNION ALL SELECT 'INFO','Running jobs','No active jobs in latest visible Agent session; verify Agent running and visibility' WHERE NOT EXISTS(SELECT 1 FROM msdb.dbo.sysjobactivity a WHERE a.session_id=(SELECT MAX(session_id) FROM msdb.dbo.syssessions) AND a.start_execution_date IS NOT NULL AND a.stop_execution_date IS NULL)
) q;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=53) INSERT #RS34Findings VALUES (53,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (53,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;


-- Daily extension: TDE and worker pressure (no new export columns)
-- CHECK 67: Group F
BEGIN TRY
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
 SELECT 67, CASE WHEN d.state<>0 OR d.source_database_id IS NOT NULL THEN 'REVIEW'
 WHEN k.encryption_state=3 AND d.is_encrypted=1 THEN 'OK'
 WHEN d.is_encrypted=1 AND (k.encryption_state IS NULL OR k.encryption_state IN (0,1)) THEN 'WARNING'
 ELSE 'REVIEW' END,
 d.name,
 CONCAT(N'Database state=',d.state_desc,N'; TDE flag=',d.is_encrypted,
 N'; encryption state=',CASE k.encryption_state WHEN 0 THEN 'NO KEY' WHEN 1 THEN 'UNENCRYPTED' WHEN 2 THEN 'ENCRYPTING' WHEN 3 THEN 'ENCRYPTED' WHEN 4 THEN 'KEY CHANGE' WHEN 5 THEN 'DECRYPTING' WHEN 6 THEN 'PROTECTION CHANGE' ELSE CASE WHEN d.is_encrypted=0 AND d.state=0 THEN 'NO VISIBLE KEY' ELSE 'UNKNOWN' END END,
 N'; progress percent=',COALESCE(CONVERT(varchar(30),k.percent_complete),'N/A'),
 N'; algorithm=',COALESCE(k.key_algorithm,'N/A'),N'; key bits=',COALESCE(CONVERT(varchar(12),k.key_length),'N/A'),
 N'; verify approved TDE policy and replica evidence')
FROM sys.databases d LEFT JOIN sys.dm_database_encryption_keys k ON k.database_id=d.database_id
WHERE d.database_id>4;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=67) INSERT #RS34Findings VALUES (67,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (67,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

BEGIN TRY
 INSERT #RS34Findings (Check_ID,Status,Item,Finding)
 SELECT 70, CASE WHEN s.Schedulers=0 OR i.max_workers_count IS NULL THEN 'REVIEW'
 WHEN w.WaitingTasks>0 OR s.PendingTasks>0 THEN 'WARNING' ELSE 'INFO' END,
 N'Instance', CONCAT(N'Visible schedulers=',s.Schedulers,N'; current visible workers=',COALESCE(s.Workers,0),
 N'; max workers=',i.max_workers_count,N'; pending worker tasks=',COALESCE(s.PendingTasks,0),
 N'; current THREADPOOL waits=',w.WaitingTasks,N'; snapshot only; repeat under workload')
FROM sys.dm_os_sys_info i
CROSS JOIN (SELECT COUNT_BIG(*) Schedulers,SUM(CONVERT(bigint,current_workers_count)) Workers,
 SUM(CONVERT(bigint,work_queue_count)) PendingTasks FROM sys.dm_os_schedulers WHERE status='VISIBLE ONLINE') s
CROSS JOIN (SELECT COUNT_BIG(*) WaitingTasks FROM sys.dm_os_waiting_tasks WHERE wait_type='THREADPOOL') w;
 IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=70) INSERT #RS34Findings VALUES (70,'REVIEW','Coverage','No rows returned; verify permissions and applicability');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (70,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- CHECK 52: SQL Server patch currency / approved baseline
-- Reference snapshot: 2026-12-08; refresh from Microsoft monthly.
-- https://learn.microsoft.com/en-us/troubleshoot/sql/releases/download-and-install-latest-updates
-- Default targets are published references, NOT organization approvals.
-- For approved policy, edit ApprovedBuild/ApprovedRevision as a pair.
-- Optional DeadlineUTC applies only to an explicitly approved target.
-- No network access, permanent objects, or additional DMV scans.
------------------------------------------------------------
BEGIN TRY
    DECLARE @P52ReferenceDate date = CONVERT(date,'20261208',112);
    DECLARE @P52MaxReferenceAge int = 90;
    DECLARE @P52Targets TABLE
    (
        MajorVersion int NOT NULL,
        Branch varchar(8) NOT NULL,
        ReferenceBuild int NOT NULL,
        ReferenceRevision int NOT NULL,
        ReferenceLabel varchar(40) NOT NULL,
        ApprovedBuild int NULL,
        ApprovedRevision int NULL,
        DeadlineUTC date NULL,
        PRIMARY KEY (MajorVersion, Branch)
    );
    INSERT @P52Targets VALUES
        (14,'CU',  3570,2,'CU31 + GDR',NULL,NULL,NULL),
        (14,'GDR', 2150,2,'GDR',       NULL,NULL,NULL),
        (15,'CU',  4510,2,'CU32 + GDR',NULL,NULL,NULL),
        (15,'GDR', 2210,4,'GDR',       NULL,NULL,NULL),
        (16,'CU',  4325,4,'CU28',      NULL,NULL,NULL),
        (16,'GDR', 1220,3,'GDR',       NULL,NULL,NULL),
        (17,'CU',  5065,9,'CU11',      NULL,NULL,NULL),
        (17,'GDR', 1155,3,'GDR',       NULL,NULL,NULL);

    DECLARE @P52Version nvarchar(128) = CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion'));
    DECLARE @P52CU nvarchar(128) = CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateLevel'));
    DECLARE @P52Major int = TRY_CONVERT(int,PARSENAME(@P52Version,4));
    DECLARE @P52Minor int = TRY_CONVERT(int,PARSENAME(@P52Version,3));
    DECLARE @P52Build int = TRY_CONVERT(int,PARSENAME(@P52Version,2));
    DECLARE @P52Revision int = TRY_CONVERT(int,PARSENAME(@P52Version,1));
    DECLARE @P52Branch varchar(8), @P52Status varchar(12), @P52Reason nvarchar(512);
    DECLARE @P52RefBuild int, @P52RefRevision int, @P52Label varchar(40),
        @P52ApprovedBuild int, @P52ApprovedRevision int, @P52Deadline date,
        @P52TargetBuild int, @P52TargetRevision int;
    -- Conservative branch identification for supported Windows build families.
    -- RTM is not presumed to be an approved GDR servicing policy.
    SET @P52Branch = CASE
        WHEN @P52Major=14 AND @P52Build BETWEEN 3000 AND 3999 THEN 'CU'
        WHEN @P52Major IN (15,16,17) AND @P52Build BETWEEN 4000 AND 5999 THEN 'CU'
        WHEN @P52Major IN (14,15) AND @P52Build BETWEEN 2000 AND 2999 THEN 'GDR'
        WHEN @P52Major IN (16,17) AND @P52Build BETWEEN 1001 AND 1999 THEN 'GDR'
        ELSE 'UNKNOWN' END;
    -- A CU label inconsistent with the inferred build family is not trusted.
    IF @P52CU LIKE 'CU%' AND @P52Branch <> 'CU' SET @P52Branch='UNKNOWN';

    SELECT @P52RefBuild=ReferenceBuild,@P52RefRevision=ReferenceRevision,@P52Label=ReferenceLabel,
        @P52ApprovedBuild=ApprovedBuild,@P52ApprovedRevision=ApprovedRevision,@P52Deadline=DeadlineUTC
    FROM @P52Targets WHERE MajorVersion=@P52Major AND Branch=@P52Branch;
    SET @P52TargetBuild=COALESCE(@P52ApprovedBuild,@P52RefBuild);
    SET @P52TargetRevision=COALESCE(@P52ApprovedRevision,@P52RefRevision);

    IF @P52Major IS NULL OR @P52Minor IS NULL OR @P52Build IS NULL OR @P52Revision IS NULL
        SELECT @P52Status='ERROR',@P52Reason=N'Invalid or missing installed build';
    ELSE IF @P52Major<=13
        SELECT @P52Status='REVIEW',@P52Reason=N'Legacy SQL version; verify service pack, lifecycle, ESU eligibility and applicable security build';
    ELSE IF @P52Minor<>0 OR @P52RefBuild IS NULL
        SELECT @P52Status='REVIEW',@P52Reason=N'Unknown or RTM servicing branch; verify applicable CU/GDR target';
    ELSE IF (@P52ApprovedBuild IS NULL AND @P52ApprovedRevision IS NOT NULL)
         OR (@P52ApprovedBuild IS NOT NULL AND @P52ApprovedRevision IS NULL)
         OR (@P52Deadline IS NOT NULL AND @P52ApprovedBuild IS NULL)
         OR @P52ApprovedRevision<0
         OR (@P52ApprovedBuild IS NOT NULL AND NOT (
             (@P52Branch='CU' AND ((@P52Major=14 AND @P52ApprovedBuild BETWEEN 3000 AND 3999)
                 OR (@P52Major IN (15,16,17) AND @P52ApprovedBuild BETWEEN 4000 AND 5999)))
             OR (@P52Branch='GDR' AND ((@P52Major IN (14,15) AND @P52ApprovedBuild BETWEEN 2000 AND 2999)
                 OR (@P52Major IN (16,17) AND @P52ApprovedBuild BETWEEN 1001 AND 1999)))))
        SELECT @P52Status='ERROR',@P52Reason=N'Invalid approved baseline configuration';
    ELSE IF @P52ApprovedBuild IS NULL AND (DATEDIFF(day,@P52ReferenceDate,CONVERT(date,SYSUTCDATETIME()))>@P52MaxReferenceAge OR @P52ReferenceDate>CONVERT(date,SYSUTCDATETIME()))
        SELECT @P52Status='REVIEW',@P52Reason=N'Published reference date is stale or future; refresh patch targets';
    ELSE IF @P52Build<@P52TargetBuild OR (@P52Build=@P52TargetBuild AND @P52Revision<@P52TargetRevision)
        SELECT @P52Status=CASE WHEN @P52Deadline IS NOT NULL AND CONVERT(date,SYSUTCDATETIME())>@P52Deadline THEN 'CRITICAL' ELSE 'WARNING' END,
            @P52Reason=CASE WHEN @P52Branch='CU' THEN N'CU update required - below selected target' ELSE N'GDR security update required - below selected target' END;
    ELSE IF @P52ApprovedBuild IS NULL
        SELECT @P52Status='INFO',@P52Reason=N'Meets published reference; approved policy not configured';
    ELSE
        SELECT @P52Status='OK',@P52Reason=N'Meets configured approved target';

    INSERT #RS34Findings (Check_ID,Status,Item,Finding)
    VALUES (52,@P52Status,N'SQL Server patch compliance',CONCAT(@P52Reason,
        N'; installed build=',COALESCE(@P52Version,N'UNKNOWN'),N'; installed CU=',COALESCE(@P52CU,N'NULL'),
        N'; branch=',@P52Branch,N'; target build=',CASE WHEN @P52TargetBuild IS NULL THEN N'N/A' ELSE CONCAT(@P52Major,N'.0.',@P52TargetBuild,N'.',@P52TargetRevision) END,
        N'; target type=',CASE WHEN @P52ApprovedBuild IS NULL THEN N'Published reference (not approved policy)' ELSE N'Approved policy' END,
        N'; published build=',CASE WHEN @P52RefBuild IS NULL THEN N'N/A' ELSE CONCAT(@P52Major,N'.0.',@P52RefBuild,N'.',@P52RefRevision) END,
        N'; published update=',COALESCE(@P52Label,'N/A'),N'; reference date=',CONVERT(char(10),@P52ReferenceDate,23),
        N'; deadline UTC=',COALESCE(CONVERT(char(10),@P52Deadline,23),'N/A'),N'; verify applicable KB and change approval'));
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (52,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 22: Export Inventory (one sample per instance)
------------------------------------------------------------
-- Inventory columns repeat on every finding for easy CSV filtering.
-- NULL means unavailable; do not replace with zero in Excel.
DECLARE @ExportHost nvarchar(128) = CONVERT(nvarchar(128), SERVERPROPERTY('ComputerNamePhysicalNetBIOS'));
DECLARE @ExportVersion nvarchar(128) = CONVERT(nvarchar(128), SERVERPROPERTY('ProductVersion'));
DECLARE @ExportLevel nvarchar(128) = CONVERT(nvarchar(128), SERVERPROPERTY('ProductLevel'));
DECLARE @ExportCU nvarchar(128) = CONVERT(nvarchar(128), SERVERPROPERTY('ProductUpdateLevel'));
DECLARE @ExportKB nvarchar(128) = CONVERT(nvarchar(128), SERVERPROPERTY('ProductUpdateReference'));
DECLARE @ExportEdition nvarchar(128) = CONVERT(nvarchar(128), SERVERPROPERTY('Edition'));
DECLARE @ExportCPU int, @ExportRAM decimal(19,2), @ExportOSDays decimal(19,2),
        @ExportSQLDays decimal(19,2), @ExportOSStart datetime2(7), @ExportSQLStart datetime2(7);
DECLARE @ExportInventoryStatus varchar(12) = 'REVIEW', @ExportInventoryError nvarchar(4000);
DECLARE @ExportInventoryUTC datetime2(7) = SYSUTCDATETIME();
BEGIN TRY
    SELECT @ExportCPU = cpu_count,
           @ExportRAM = CAST(physical_memory_kb / 1048576.0 AS decimal(19,2)),
           @ExportOSDays = CAST(ms_ticks / 86400000.0 AS decimal(19,2)),
           @ExportSQLDays = CAST((ms_ticks - sqlserver_start_time_ms_ticks) / 86400000.0 AS decimal(19,2)),
           @ExportSQLStart = sqlserver_start_time,
           @ExportOSStart = DATEADD(SECOND, -CONVERT(int, (ms_ticks / 1000) % 86400),
               DATEADD(DAY, -CONVERT(int, ms_ticks / 86400000), @ExportInventoryUTC)),
           @ExportInventoryStatus = 'OK'
    FROM sys.dm_os_sys_info;
END TRY
BEGIN CATCH
    SET @ExportInventoryStatus = 'ERROR';
    SET @ExportInventoryError = ERROR_MESSAGE();
END CATCH;

-- GROUP B: Check 28
BEGIN TRY
 IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0
    INSERT #RS34Findings VALUES (28,'INFO','Not applicable','HADR disabled; FCI-only quorum requires separate WSFC assessment');
 ELSE IF NOT EXISTS (SELECT 1 FROM sys.availability_groups)
    INSERT #RS34Findings VALUES (28,'REVIEW','Coverage','No visible AG metadata; confirm applicability and permissions');
 ELSE BEGIN
    INSERT #RS34Findings
    SELECT 28, CASE WHEN e.endpoint_id IS NULL THEN 'REVIEW'
 WHEN e.state_desc <> 'STARTED' THEN 'CRITICAL'
 WHEN t.port IS NULL THEN 'REVIEW' ELSE 'INFO' END,
 CONCAT(N'HADR endpoint: ',COALESCE(e.name,N'<not visible>')),
 CONCAT(N'State=',COALESCE(e.state_desc,'UNKNOWN'),'; port=',t.port,
 '; authentication=',e.connection_auth_desc,'; encryption=',e.encryption_algorithm_desc,
 '; port must match configured replica URL; no network reachability test performed')
FROM (VALUES (1)) x(n)
LEFT JOIN sys.database_mirroring_endpoints e ON 1=1
LEFT JOIN sys.tcp_endpoints t ON t.endpoint_id=e.endpoint_id;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=28)
      INSERT #RS34Findings VALUES (28,'REVIEW','Coverage','No visible applicable rows; verify topology, permissions and role');
 END;
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (28,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

-- GROUP B: Check 29
BEGIN TRY
 IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0
    INSERT #RS34Findings VALUES (29,'INFO','Not applicable','HADR disabled; FCI-only quorum requires separate WSFC assessment');
 ELSE IF NOT EXISTS (SELECT 1 FROM sys.availability_groups)
    INSERT #RS34Findings VALUES (29,'REVIEW','Coverage','No visible AG metadata; confirm applicability and permissions');
 ELSE BEGIN
    INSERT #RS34Findings
    SELECT 29, CASE WHEN quorum_state=2 THEN 'CRITICAL' WHEN quorum_state=1 THEN 'INFO' ELSE 'REVIEW' END,
 CONCAT(N'Cluster: ',cluster_name), CONCAT(N'Quorum type=',quorum_type_desc,'; state=',quorum_state_desc,
 '; verify dynamic votes and witness through WSFC before maintenance') FROM sys.dm_hadr_cluster;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=29)
      INSERT #RS34Findings VALUES (29,'REVIEW','Coverage','No visible WSFC quorum row; verify topology and permissions');
    INSERT #RS34Findings
    SELECT 29, CASE WHEN member_state_desc IN ('NODE_DOWN','FAILED') THEN 'WARNING' ELSE 'INFO' END,
 CONCAT(N'Cluster member: ',member_name), CONCAT(N'Type=',member_type_desc,'; state=',member_state_desc,'; votes=',number_of_quorum_votes)
 FROM sys.dm_hadr_cluster_members;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=29)
      INSERT #RS34Findings VALUES (29,'REVIEW','Coverage','No visible applicable rows; verify topology, permissions and role');
 END;
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (29,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

-- GROUP B: Check 50
BEGIN TRY
 IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0
    INSERT #RS34Findings VALUES (50,'INFO','Not applicable','HADR disabled; FCI-only quorum requires separate WSFC assessment');
 ELSE IF NOT EXISTS (SELECT 1 FROM sys.availability_groups)
    INSERT #RS34Findings VALUES (50,'REVIEW','Coverage','No visible AG metadata; confirm applicability and permissions');
 ELSE BEGIN
    INSERT #RS34Findings
    SELECT 50, CASE WHEN c.is_database_joined=0 THEN 'WARNING'
 WHEN c.is_database_joined IS NULL OR c.is_failover_ready IS NULL THEN 'REVIEW'
 WHEN a.availability_mode_desc='SYNCHRONOUS_COMMIT' AND c.is_failover_ready=0 THEN 'WARNING'
 ELSE 'INFO' END,
 CONCAT(g.name,'/',d.database_name,'/',a.replica_server_name),
 CONCAT(N'Mode=',a.availability_mode_desc,'; joined=',c.is_database_joined,'; failover ready=',c.is_failover_ready,
 '; cluster metadata only; verify target role, synchronization, quorum and application readiness')
 FROM sys.availability_groups g
 JOIN sys.availability_replicas a ON a.group_id=g.group_id
 JOIN sys.availability_databases_cluster d ON d.group_id=g.group_id
 JOIN sys.dm_hadr_availability_replica_states r ON r.group_id=a.group_id AND r.replica_id=a.replica_id
 LEFT JOIN sys.dm_hadr_database_replica_cluster_states c ON c.replica_id=a.replica_id AND c.group_database_id=d.group_database_id
 WHERE r.role_desc='SECONDARY';
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=50)
      INSERT #RS34Findings VALUES (50,'REVIEW','Coverage','No visible applicable rows; verify topology, permissions and role');
 END;
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (50,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

-- CHECK 13: retained deadlock evidence (no file scan).
BEGIN TRY
DECLARE @D13Target xml, @D13Raw nvarchar(max), @D13Now datetimeoffset(7)=TODATETIMEOFFSET(SYSUTCDATETIME(),'+00:00');
DECLARE @D13Recent bigint=0,@D13Invalid bigint=0,@D13Oldest datetimeoffset(7),@D13Truncated int;
SELECT @D13Raw=t.target_data FROM sys.dm_xe_sessions x JOIN sys.dm_xe_session_targets t ON x.address=t.event_session_address WHERE x.name='system_health' AND t.target_name='ring_buffer';
IF DATALENGTH(@D13Raw)<=8388608 SET @D13Target=TRY_CONVERT(xml,@D13Raw);
IF @D13Target IS NULL
 INSERT #RS34Findings VALUES (13,'REVIEW','Coverage','system_health ring buffer unavailable, invalid or exceeds 8 MiB parse cap; use targeted XE investigation');
ELSE
BEGIN
 SET @D13Truncated=@D13Target.value('(/RingBufferTarget/@truncated)[1]','int');
 SELECT @D13Recent=COALESCE(SUM(CONVERT(bigint,CASE WHEN a.EventUTC>=DATEADD(hour,-24,@D13Now) AND a.EventUTC<=@D13Now THEN 1 ELSE 0 END)),0),
 @D13Invalid=COALESCE(SUM(CONVERT(bigint,CASE WHEN a.EventUTC IS NULL OR a.EventUTC>@D13Now THEN 1 ELSE 0 END)),0)
 FROM @D13Target.nodes('/RingBufferTarget/event[@name="xml_deadlock_report"]') e(n)
 CROSS APPLY (SELECT TRY_CONVERT(datetimeoffset(7),e.n.value('(@timestamp)[1]','nvarchar(50)'),127) AS EventUTC) a;
 SELECT @D13Oldest=MIN(TRY_CONVERT(datetimeoffset(7),e.n.value('(@timestamp)[1]','nvarchar(50)'),127)) FROM @D13Target.nodes('/RingBufferTarget/event') e(n);
 INSERT #RS34Findings VALUES (13,CASE WHEN @D13Recent>0 THEN 'WARNING' ELSE 'REVIEW' END,'Retained deadlocks',CONCAT('Observed last 24h=',@D13Recent,'; invalid or future deadlock timestamps=',@D13Invalid,'; oldest retained event UTC=',CONVERT(varchar(40),@D13Oldest,127),'; XML truncated=',@D13Truncated,'; retained ring buffer only; zero is not proof of no deadlocks'));
 IF @D13Invalid>0 OR @D13Truncated=1 OR @D13Oldest IS NULL OR @D13Oldest>DATEADD(hour,-24,@D13Now)
 INSERT #RS34Findings VALUES (13,'REVIEW','Coverage','Retained history is incomplete or uncertain; use targeted XE file investigation');
END;
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (13,'ERROR',CASE WHEN ERROR_NUMBER()=1222 THEN 'Lock timeout - collection incomplete' ELSE 'Check failed' END,CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- CHECK 51: Group F
BEGIN TRY
INSERT #RS34Findings
SELECT 51,CASE WHEN CONVERT(int,value_in_use)=1 THEN 'REVIEW' ELSE 'INFO' END,name,
 CONCAT('Enabled=',CONVERT(int,value_in_use),'; verify approved security baseline')
FROM sys.configurations WHERE name IN ('xp_cmdshell','Ole Automation Procedures','clr enabled','Ad Hoc Distributed Queries','cross db ownership chaining','remote admin connections');
IF ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
 INSERT #RS34Findings VALUES (51,'REVIEW','Coverage','Full privileged login visibility not established');
ELSE
BEGIN
 INSERT #RS34Findings
 SELECT 51,CASE WHEN p.is_disabled=0 THEN 'REVIEW' ELSE 'INFO' END,p.name,
 CONCAT('Direct role=',r.name,'; disabled=',p.is_disabled,'; type=',p.type_desc,'; verify authorization; nested and effective permissions not assessed')
 FROM sys.server_role_members m JOIN sys.server_principals r ON r.principal_id=m.role_principal_id JOIN sys.server_principals p ON p.principal_id=m.member_principal_id
 WHERE r.name IN ('sysadmin','securityadmin','serveradmin','setupadmin','processadmin','diskadmin','dbcreator','bulkadmin');
 INSERT #RS34Findings
 SELECT 51,CASE WHEN is_disabled=0 THEN 'REVIEW' ELSE 'INFO' END,name,CONCAT('Built-in administrator SID 0x01; disabled=',is_disabled,'; verify policy') FROM sys.server_principals WHERE sid=0x01;
END;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=51) INSERT #RS34Findings VALUES (51,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (51,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- CHECK 69: Group F
BEGIN TRY
INSERT #RS34Findings
SELECT 69,CASE WHEN k.database_id IS NULL OR k.encryptor_type IS NULL THEN 'REVIEW'
 WHEN k.encryptor_type<>'CERTIFICATE' THEN 'REVIEW'
 WHEN c.certificate_id IS NULL THEN 'REVIEW'
 WHEN c.pvt_key_encryption_type='NA' THEN 'WARNING'
 WHEN c.pvt_key_last_backup_date IS NULL THEN 'WARNING'
 WHEN c.expiry_date<=DATEADD(day,30,GETUTCDATE()) THEN 'REVIEW' ELSE 'INFO' END,
 d.name,CONCAT('Protector type=',COALESCE(k.encryptor_type,'UNKNOWN'),'; thumbprint=',COALESCE(CONVERT(varchar(42),k.encryptor_thumbprint,1),'UNKNOWN'),'; certificate=',COALESCE(c.name,'NOT VISIBLE'),'; expiry UTC=',COALESCE(CONVERT(varchar(30),c.expiry_date,121),'UNKNOWN'),'; private key export=',COALESCE(CONVERT(varchar(30),c.pvt_key_last_backup_date,121),'UNKNOWN'),'; private key type=',COALESCE(c.pvt_key_encryption_type,'UNKNOWN'),'; expiry alone does not stop TDE; verify secure backup and each replica')
FROM sys.databases d LEFT JOIN sys.dm_database_encryption_keys k ON k.database_id=d.database_id
LEFT JOIN master.sys.certificates c ON k.encryptor_type='CERTIFICATE' AND c.thumbprint=k.encryptor_thumbprint
WHERE d.database_id>4 AND (d.is_encrypted=1 OR k.encryption_state IN (2,3,4,5,6));
IF NOT EXISTS(SELECT 1 FROM #RS34Findings WHERE Check_ID=69)
 INSERT #RS34Findings VALUES (69,'REVIEW','Coverage','No active TDE protectors observed; verify Check 67 and metadata visibility');
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=69) INSERT #RS34Findings VALUES (69,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (69,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- CHECK 71: Group F
BEGIN TRY
INSERT #RS34Findings
SELECT 71,CASE WHEN COUNT_BIG(*)=0 THEN 'REVIEW'
 WHEN SUM(CASE WHEN c.encrypt_option='FALSE' THEN CONVERT(bigint,1) ELSE CONVERT(bigint,0) END)>0 THEN 'REVIEW' ELSE 'INFO' END,
 'User TCP connections',CONCAT('Observed=',COUNT_BIG(*),'; encrypted=',COALESCE(SUM(CONVERT(bigint,CASE WHEN c.encrypt_option='TRUE' THEN 1 ELSE 0 END)),0),'; unencrypted=',COALESCE(SUM(CONVERT(bigint,CASE WHEN c.encrypt_option='FALSE' THEN 1 ELSE 0 END)),0),'; unknown=',COALESCE(SUM(CONVERT(bigint,CASE WHEN c.encrypt_option IS NULL OR c.encrypt_option NOT IN ('TRUE','FALSE') THEN 1 ELSE 0 END)),0),'; snapshot only; TLS protocol, certificate trust, expiry and Force Encryption not proven')
FROM sys.dm_exec_connections c JOIN sys.dm_exec_sessions ses ON ses.session_id=c.session_id
WHERE ses.is_user_process=1 AND c.net_transport='TCP' AND c.parent_connection_id IS NULL AND c.session_id<>@@SPID;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=71) INSERT #RS34Findings VALUES (71,'REVIEW','Coverage','No rows returned; verify visibility and applicability');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (71,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line ',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- CHECK 80: local collection coverage (not a health verdict).
-- Keep this list synchronized with the daily contract as groups are integrated.
-- GROUP G: Check 21
BEGIN TRY
INSERT #RS34Findings
SELECT 21, CASE WHEN p.LastGood IS NULL OR p.LastGood<=CONVERT(datetime,'19000101',112) OR p.LastGood>GETDATE() THEN 'REVIEW' WHEN p.LastGood<DATEADD(day,-8,GETDATE()) THEN 'WARNING' ELSE 'INFO' END,
 d.name, CONCAT('Last successful CHECKDB=',COALESCE(CONVERT(varchar(30),p.LastGood,121),'Unknown'),'; example threshold=8 days; AG evidence may reflect primary; not proof of local replica integrity')
FROM sys.databases d CROSS APPLY (SELECT TRY_CONVERT(datetime,DATABASEPROPERTYEX(d.name,'LastGoodCheckDbTime')) AS LastGood) p
WHERE d.state=0 AND d.database_id<>2 AND d.source_database_id IS NULL;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=21) INSERT #RS34Findings VALUES (21,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (21,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- GROUP G: Check 22
BEGIN TRY
INSERT #RS34Findings
SELECT 22, CASE WHEN value<>value_in_use THEN 'REVIEW' ELSE 'INFO' END, name,
 CONCAT('Configured=',CONVERT(nvarchar(128),value),'; effective=',CONVERT(nvarchar(128),value_in_use),'; dynamic=',is_dynamic,'; difference may be intentional; compare approved baseline')
FROM sys.configurations WHERE name IN ('max server memory (MB)','min server memory (MB)','max degree of parallelism','cost threshold for parallelism','backup compression default','optimize for ad hoc workloads','max worker threads');
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=22) INSERT #RS34Findings VALUES (22,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (22,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- GROUP G: Check 43
BEGIN TRY
INSERT #RS34Findings
SELECT 43, CASE WHEN EXISTS (SELECT 1 FROM msdb.dbo.sysalerts a JOIN msdb.dbo.sysnotifications n ON n.alert_id=a.id JOIN msdb.dbo.sysoperators o ON o.id=n.operator_id WHERE a.message_id=v.ErrorNumber AND a.enabled=1 AND o.enabled=1 AND (n.notification_method & 1)=1 AND NULLIF(LTRIM(RTRIM(o.email_address)),'') IS NOT NULL) THEN 'INFO' ELSE 'REVIEW' END,
 CONCAT('Error ',v.ErrorNumber), 'Exact-error enabled email alert coverage assessment; INFO means matching configuration only; severity alerts or external monitoring may cover gaps; verify filters, Agent and delivery separately'
FROM (VALUES(823),(824),(825)) v(ErrorNumber);
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=43) INSERT #RS34Findings VALUES (43,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (43,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

-- GROUP G: Check 45
BEGIN TRY
INSERT #RS34Findings
SELECT 45, CASE WHEN is_auto_close_on=1 OR is_auto_shrink_on=1 OR page_verify_option_desc<>'CHECKSUM' OR is_auto_update_stats_on=0 OR is_auto_create_stats_on=0 THEN 'REVIEW' ELSE 'INFO' END,
 name, CONCAT('Auto close=',is_auto_close_on,'; auto shrink=',is_auto_shrink_on,'; page verify=',page_verify_option_desc,'; auto update stats=',is_auto_update_stats_on,'; auto create stats=',is_auto_create_stats_on,'; compatibility=',compatibility_level,'; review approved application exceptions')
FROM sys.databases WHERE database_id>4 AND state=0 AND source_database_id IS NULL;
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=45) INSERT #RS34Findings VALUES (45,'REVIEW','Coverage','No rows returned; verify applicability and permissions');
END TRY
BEGIN CATCH
 INSERT #RS34Findings VALUES (45,'ERROR','Check failed',CONCAT('Error ',ERROR_NUMBER(),'; line=',ERROR_LINE(),'; ',ERROR_MESSAGE()));
END CATCH;

DECLARE @A80Expected TABLE (Check_ID int PRIMARY KEY);
INSERT @A80Expected VALUES (1),(2),(3),(4),(5),(7),(8),(9),(10),(11),(12),(13),(14),(18),(27),(28),(29),(39),(40),(41),(42),(48),(50),(52),(53),(67),(70),(51),(69),(71),(21),(22),(43),(45);
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 80,'ERROR',CONCAT('Check ',e.Check_ID),N'Expected check produced no rows'
FROM @A80Expected e WHERE NOT EXISTS (SELECT 1 FROM #RS34Findings f WHERE f.Check_ID=e.Check_ID);
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 80,'ERROR',CONCAT('Check ',e.Check_ID),N'Expected check reported an execution error; inspect original findings'
FROM @A80Expected e WHERE EXISTS (SELECT 1 FROM #RS34Findings f WHERE f.Check_ID=e.Check_ID AND f.Status='ERROR');
INSERT #RS34Findings (Check_ID,Status,Item,Finding)
SELECT 80,'REVIEW',CONCAT('Check ',e.Check_ID),N'Coverage fallback returned; verify applicability and visibility'
FROM @A80Expected e WHERE EXISTS (SELECT 1 FROM #RS34Findings f WHERE f.Check_ID=e.Check_ID AND f.Item=N'Coverage' AND f.Status='REVIEW');
IF @ExportInventoryStatus <> 'OK'
    INSERT #RS34Findings VALUES (80,'ERROR',N'Export inventory',N'Inventory collection did not complete; inspect Inventory_Error');
IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=80)
    INSERT #RS34Findings VALUES (80,'INFO',N'Local coverage',N'All 34 expected check IDs returned rows without explicit execution errors or coverage fallback; object visibility and external expected server coverage are not proven');

------------------------------------------------------------
-- SECTION 23: Single Export Result
------------------------------------------------------------
-- One row per finding, not per server. Derive summary and exceptions in Excel.
-- Run IDs are per-instance, not shared across the registered server group.
-- Compare the expected server list against returned servers separately.
-- SQL supplies the former SSMS prefix: disable SSMS automatic server/login columns.
DECLARE @ExportFinishedUTC datetime2(7) = SYSUTCDATETIME();
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS [Server Name],
       CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       @ExportFinishedUTC AS Capture_Time_UTC,
       Check_ID, Status, Item, Finding,
       CONVERT(char(36), @ExportRunID) AS Instance_Run_ID,
       @ExportStartedUTC AS Collection_Start_UTC,
       '55-v3.0-dev' AS Export_Schema,
       @ExportHost AS Host_Name,
       @ExportVersion AS SQL_Version,
       @ExportLevel AS Product_Level,
       @ExportCU AS CU_Level,
       @ExportKB AS KB_Reference,
       @ExportEdition AS SQL_Edition,
       CAST(SERVERPROPERTY('IsClustered') AS int) AS Is_Clustered,
       CAST(SERVERPROPERTY('IsHadrEnabled') AS int) AS Always_On_Enabled,
       @ExportCPU AS Logical_CPU,
       @ExportRAM AS RAM_GB,
       @ExportOSDays AS Windows_Uptime_Days,
       @ExportSQLDays AS SQL_Uptime_Days,
       @ExportOSStart AS Estimated_Windows_Start_UTC,
       @ExportSQLStart AS SQL_Start_Time_Local,
       @ExportInventoryStatus AS Inventory_Status,
       @ExportInventoryError AS Inventory_Error,
       TRY_CONVERT(nvarchar(512), v.v0) AS AG_Role,
       TRY_CONVERT(nvarchar(512), v.v1) AS AG_Sync_State,
       TRY_CONVERT(nvarchar(512), v.v2) AS AG_Commit_Mode,
       TRY_CONVERT(bigint, v.v3) AS AG_Send_Queue_KB,
       TRY_CONVERT(bigint, v.v4) AS AG_Redo_Queue_KB,
       TRY_CONVERT(bigint, v.v5) AS AG_Is_Local,
       TRY_CONVERT(decimal(28,6), v.v6) AS Disk_Free_GB,
       TRY_CONVERT(decimal(28,6), v.v7) AS Disk_Free_Pct,
       TRY_CONVERT(decimal(28,6), v.v8) AS Log_Size_MB,
       TRY_CONVERT(decimal(28,6), v.v9) AS Log_Used_Pct,
       TRY_CONVERT(decimal(28,6), v.v10) AS Log_Free_MB,
       TRY_CONVERT(decimal(28,6), v.v11) AS Log_Volume_Free_MB,
       TRY_CONVERT(nvarchar(512), v.v12) AS Log_Reuse_Wait,
       TRY_CONVERT(bigint, v.v13) AS Log_Growable_Files,
       TRY_CONVERT(datetime2(3), v.v14, 121) AS Backup_Full_Local,
       TRY_CONVERT(datetime2(3), v.v15, 121) AS Backup_Diff_Local,
       TRY_CONVERT(datetime2(3), v.v16, 121) AS Backup_Log_Local,
       TRY_CONVERT(bigint, v.v17) AS Backup_Log_Age_Min,
       TRY_CONVERT(bigint, v.v18) AS Backup_Log_Threshold_Min,
       TRY_CONVERT(nvarchar(512), v.v19) AS Backup_Recovery_Model,
       TRY_CONVERT(bigint, v.v20) AS CPU_SQL_Pct,
       TRY_CONVERT(bigint, v.v21) AS CPU_Total_Pct,
       TRY_CONVERT(bigint, v.v22) AS CPU_Sample_Age_Sec,
       TRY_CONVERT(bigint, v.v23) AS CPU_Runnable_Tasks,
       TRY_CONVERT(bigint, v.v24) AS CPU_Schedulers,
       TRY_CONVERT(bigint, v.v25) AS CPU_Workers,
       TRY_CONVERT(bigint, v.v26) AS Memory_OS_Available_MB,
       TRY_CONVERT(bigint, v.v27) AS Memory_SQL_Physical_MB,
       TRY_CONVERT(bigint, v.v28) AS Memory_Grants_Pending,
       TRY_CONVERT(bigint, v.v29) AS Memory_Configured_MB,
       TRY_CONVERT(bigint, v.v30) AS Memory_SQL_Physical_Low,
       TRY_CONVERT(bigint, v.v31) AS Memory_SQL_Virtual_Low,
       TRY_CONVERT(nvarchar(512), v.v32) AS Memory_OS_State,
       TRY_CONVERT(nvarchar(512), v.v33) AS Request_Database,
       TRY_CONVERT(nvarchar(512), v.v34) AS Request_Wait,
       TRY_CONVERT(nvarchar(512), v.v35) AS Request_Command,
       TRY_CONVERT(bigint, v.v36) AS Request_Blocker_ID,
       TRY_CONVERT(bigint, v.v37) AS Request_Elapsed_MS,
       TRY_CONVERT(bigint, v.v38) AS Request_Open_Transactions,
       TRY_CONVERT(bigint, v.v39) AS Request_Is_Blocker,
       TRY_CONVERT(decimal(28,6), v.v40) AS TempDB_Data_MB,
       TRY_CONVERT(decimal(28,6), v.v41) AS TempDB_Unallocated_MB,
       TRY_CONVERT(decimal(28,6), v.v42) AS TempDB_Version_Store_MB,
       TRY_CONVERT(decimal(28,6), v.v43) AS TempDB_Internal_MB,
       TRY_CONVERT(nvarchar(512), v.v44) AS IO_File_Type,
       TRY_CONVERT(decimal(28,6), v.v45) AS IO_Current_Read_MS,
       TRY_CONVERT(decimal(28,6), v.v46) AS IO_Current_Write_MS,
       TRY_CONVERT(decimal(28,6), v.v47) AS IO_Historical_Read_MS,
       TRY_CONVERT(decimal(28,6), v.v48) AS IO_Historical_Write_MS,
       TRY_CONVERT(bigint, v.v49) AS IO_Interval_Reads,
       TRY_CONVERT(bigint, v.v50) AS IO_Interval_Writes,
       TRY_CONVERT(bigint, v.v51) AS IO_Valid_Sample,
       TRY_CONVERT(bigint, v.v52) AS IO_Approx_Seconds,
       TRY_CONVERT(bigint, v.v53) AS Maintenance_Candidate_Jobs,
       TRY_CONVERT(bigint, v.v54) AS Maintenance_Enabled_Jobs,
       TRY_CONVERT(bigint, v.v55) AS Maintenance_Enabled_Schedule,
       TRY_CONVERT(bigint, v.v56) AS Maintenance_Recent_Success,
       TRY_CONVERT(bigint, v.v57) AS Maintenance_Latest_Failed,
       TRY_CONVERT(bigint, v.v58) AS Maintenance_Age_Limit_Days,
       CASE WHEN TRY_CONVERT(datetime2(3), v.v59, 121)>CONVERT(datetime2,'19000101',112) THEN TRY_CONVERT(datetime2(3), v.v59, 121) END AS Maintenance_Last_Good_CHECKDB,
       TRY_CONVERT(bigint, v.v60) AS Suspect_Page_Event,
       TRY_CONVERT(bigint, v.v61) AS Suspect_Page_Error_Count,
       TRY_CONVERT(nvarchar(512), v.v62) AS Growth_File_Type,
       TRY_CONVERT(decimal(28,6), v.v63) AS Growth_Allocated_MB,
       TRY_CONVERT(decimal(28,6), v.v64) AS Growth_Volume_Free_MB,
       TRY_CONVERT(bigint, v.v65) AS Growth_Max_Pages,
       TRY_CONVERT(bigint, v.v66) AS Growth_Value,
       TRY_CONVERT(bigint, v.v67) AS Growth_Is_Percent,
       TRY_CONVERT(bigint, v.v68) AS Error_Log_Size_Bytes,
       TRY_CONVERT(nvarchar(512), v.v69) AS Query_Store_Desired,
       TRY_CONVERT(nvarchar(512), v.v70) AS Query_Store_Actual,
       TRY_CONVERT(bigint, v.v71) AS Query_Store_Readonly_Reason,
       TRY_CONVERT(bigint, v.v72) AS Query_Store_Used_MB,
       TRY_CONVERT(bigint, v.v73) AS Query_Store_Max_MB,
       TRY_CONVERT(bigint, v.v74) AS Job_Running_Min,
       TRY_CONVERT(bigint, v.v75) AS Job_Failed_Run_Date,
       TRY_CONVERT(bigint, v.v76) AS Job_Failed_Run_Time,
       TRY_CONVERT(nvarchar(512), v.v77) AS Service_Startup,
       TRY_CONVERT(nvarchar(512), v.v78) AS DB_Recovery_Model,
       TRY_CONVERT(bigint, v.v79) AS DB_Read_Only
FROM #RS34Findings f
CROSS APPLY (SELECT CONVERT(nvarchar(max),N'; ')+COALESCE(f.Finding,N'')+N'; ' AS Payload) txt
CROSS APPLY (SELECT
    CASE WHEN f.Check_ID=4 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Role=', txt.Payload),0) END AS p0,
    CASE WHEN f.Check_ID=4 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; sync=', txt.Payload),0) END AS p1,
    CASE WHEN f.Check_ID=4 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; mode=', txt.Payload),0) END AS p2,
    CASE WHEN f.Check_ID=4 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; send KB=', txt.Payload),0) END AS p3,
    CASE WHEN f.Check_ID=4 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; redo KB=', txt.Payload),0) END AS p4,
    CASE WHEN f.Check_ID=4 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; local=', txt.Payload),0) END AS p5,
    CASE WHEN f.Check_ID=5 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Free GB=', txt.Payload),0) END AS p6,
    CASE WHEN f.Check_ID=5 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; free %=', txt.Payload),0) END AS p7,
    CASE WHEN f.Check_ID=7 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Log MB=', txt.Payload),0) END AS p8,
    CASE WHEN f.Check_ID=7 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; used %=', txt.Payload),0) END AS p9,
    CASE WHEN f.Check_ID=7 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; free MB=', txt.Payload),0) END AS p10,
    CASE WHEN f.Check_ID=7 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; minimum log volume free MB=', txt.Payload),0) END AS p11,
    CASE WHEN f.Check_ID=7 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; reuse wait=', txt.Payload),0) END AS p12,
    CASE WHEN f.Check_ID=7 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; files with estimated growth capacity=', txt.Payload),0) END AS p13,
    CASE WHEN f.Check_ID=8 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; full=', txt.Payload),0) END AS p14,
    CASE WHEN f.Check_ID=8 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; diff=', txt.Payload),0) END AS p15,
    CASE WHEN f.Check_ID=8 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; log=', txt.Payload),0) END AS p16,
    CASE WHEN f.Check_ID=8 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; log age min=', txt.Payload),0) END AS p17,
    CASE WHEN f.Check_ID=8 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; log threshold min=', txt.Payload),0) END AS p18,
    CASE WHEN f.Check_ID=8 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; recovery=', txt.Payload),0) END AS p19,
    CASE WHEN f.Check_ID=10 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; SQL %=', txt.Payload),0) END AS p20,
    CASE WHEN f.Check_ID=10 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; total %=', txt.Payload),0) END AS p21,
    CASE WHEN f.Check_ID=10 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; sample age seconds=', txt.Payload),0) END AS p22,
    CASE WHEN f.Check_ID=10 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Runnable tasks=', txt.Payload),0) END AS p23,
    CASE WHEN f.Check_ID=10 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; schedulers=', txt.Payload),0) END AS p24,
    CASE WHEN f.Check_ID=10 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; current workers=', txt.Payload),0) END AS p25,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; OS available MB=', txt.Payload),0) END AS p26,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; SQL physical MB=', txt.Payload),0) END AS p27,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Count=', txt.Payload),0) END AS p28,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Configured MB=', txt.Payload),0) END AS p29,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; SQL physical low=', txt.Payload),0) END AS p30,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; SQL virtual low=', txt.Payload),0) END AS p31,
    CASE WHEN f.Check_ID=11 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; OS status=', txt.Payload),0) END AS p32,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; DB=', txt.Payload),0) END AS p33,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; wait=', txt.Payload),0) END AS p34,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; command=', txt.Payload),0) END AS p35,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; blocker=', txt.Payload),0) END AS p36,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; elapsed ms=', txt.Payload),0) END AS p37,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; open transactions=', txt.Payload),0) END AS p38,
    CASE WHEN f.Check_ID=12 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; is blocker=', txt.Payload),0) END AS p39,
    CASE WHEN f.Check_ID=14 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Data MB=', txt.Payload),0) END AS p40,
    CASE WHEN f.Check_ID=14 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; unallocated MB=', txt.Payload),0) END AS p41,
    CASE WHEN f.Check_ID=14 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; version store MB=', txt.Payload),0) END AS p42,
    CASE WHEN f.Check_ID=14 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; internal MB=', txt.Payload),0) END AS p43,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Type=', txt.Payload),0) END AS p44,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; current read ms=', txt.Payload),0) END AS p45,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; current write ms=', txt.Payload),0) END AS p46,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; historical read ms=', txt.Payload),0) END AS p47,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; historical write ms=', txt.Payload),0) END AS p48,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; interval reads=', txt.Payload),0) END AS p49,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; interval writes=', txt.Payload),0) END AS p50,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; valid sample=', txt.Payload),0) END AS p51,
    CASE WHEN f.Check_ID=18 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; approx seconds=', txt.Payload),0) END AS p52,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Candidate jobs=', txt.Payload),0) END AS p53,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; enabled=', txt.Payload),0) END AS p54,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; enabled schedule=', txt.Payload),0) END AS p55,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; recent successful job outcomes=', txt.Payload),0) END AS p56,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; latest failed outcomes=', txt.Payload),0) END AS p57,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; example age limit days=', txt.Payload),0) END AS p58,
    CASE WHEN f.Check_ID=39 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Last good CHECKDB=', txt.Payload),0) END AS p59,
    CASE WHEN f.Check_ID=40 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Suspect page event=', txt.Payload),0) END AS p60,
    CASE WHEN f.Check_ID=40 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; errors=', txt.Payload),0) END AS p61,
    CASE WHEN f.Check_ID=41 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Type=', txt.Payload),0) END AS p62,
    CASE WHEN f.Check_ID=41 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; allocated MB=', txt.Payload),0) END AS p63,
    CASE WHEN f.Check_ID=41 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; volume free MB=', txt.Payload),0) END AS p64,
    CASE WHEN f.Check_ID=41 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; max pages=', txt.Payload),0) END AS p65,
    CASE WHEN f.Check_ID=41 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; growth=', txt.Payload),0) END AS p66,
    CASE WHEN f.Check_ID=41 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; percent growth=', txt.Payload),0) END AS p67,
    CASE WHEN f.Check_ID=42 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Size bytes=', txt.Payload),0) END AS p68,
    CASE WHEN f.Check_ID=48 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Desired=', txt.Payload),0) END AS p69,
    CASE WHEN f.Check_ID=48 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; actual=', txt.Payload),0) END AS p70,
    CASE WHEN f.Check_ID=48 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; readonly reason=', txt.Payload),0) END AS p71,
    CASE WHEN f.Check_ID=48 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; used MB=', txt.Payload),0) END AS p72,
    CASE WHEN f.Check_ID=48 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; max MB=', txt.Payload),0) END AS p73,
    CASE WHEN f.Check_ID=53 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Running minutes=', txt.Payload),0) END AS p74,
    CASE WHEN f.Check_ID=9 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; Failed run date=', txt.Payload),0) END AS p75,
    CASE WHEN f.Check_ID=9 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; time=', txt.Payload),0) END AS p76,
    CASE WHEN f.Check_ID=2 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; startup=', txt.Payload),0) END AS p77,
    CASE WHEN f.Check_ID=3 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; recovery=', txt.Payload),0) END AS p78,
    CASE WHEN f.Check_ID=3 AND f.Status<>'ERROR' AND f.Item<>N'Coverage' AND f.Item<>N'Check failed' THEN NULLIF(CHARINDEX(N'; read only=', txt.Payload),0) END AS p79
) p
CROSS APPLY (SELECT
    CASE WHEN p.p0 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p0+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p0+7)>=p.p0+7 THEN CHARINDEX(N'; ',txt.Payload,p.p0+7)-(p.p0+7) ELSE 0 END))),N'') END AS v0,
    CASE WHEN p.p1 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p1+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p1+7)>=p.p1+7 THEN CHARINDEX(N'; ',txt.Payload,p.p1+7)-(p.p1+7) ELSE 0 END))),N'') END AS v1,
    CASE WHEN p.p2 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p2+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p2+7)>=p.p2+7 THEN CHARINDEX(N'; ',txt.Payload,p.p2+7)-(p.p2+7) ELSE 0 END))),N'') END AS v2,
    CASE WHEN p.p3 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p3+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p3+10)>=p.p3+10 THEN CHARINDEX(N'; ',txt.Payload,p.p3+10)-(p.p3+10) ELSE 0 END))),N'') END AS v3,
    CASE WHEN p.p4 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p4+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p4+10)>=p.p4+10 THEN CHARINDEX(N'; ',txt.Payload,p.p4+10)-(p.p4+10) ELSE 0 END))),N'') END AS v4,
    CASE WHEN p.p5 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p5+8,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p5+8)>=p.p5+8 THEN CHARINDEX(N'; ',txt.Payload,p.p5+8)-(p.p5+8) ELSE 0 END))),N'') END AS v5,
    CASE WHEN p.p6 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p6+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p6+10)>=p.p6+10 THEN CHARINDEX(N'; ',txt.Payload,p.p6+10)-(p.p6+10) ELSE 0 END))),N'') END AS v6,
    CASE WHEN p.p7 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p7+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p7+9)>=p.p7+9 THEN CHARINDEX(N'; ',txt.Payload,p.p7+9)-(p.p7+9) ELSE 0 END))),N'') END AS v7,
    CASE WHEN p.p8 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p8+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p8+9)>=p.p8+9 THEN CHARINDEX(N'; ',txt.Payload,p.p8+9)-(p.p8+9) ELSE 0 END))),N'') END AS v8,
    CASE WHEN p.p9 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p9+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p9+9)>=p.p9+9 THEN CHARINDEX(N'; ',txt.Payload,p.p9+9)-(p.p9+9) ELSE 0 END))),N'') END AS v9,
    CASE WHEN p.p10 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p10+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p10+10)>=p.p10+10 THEN CHARINDEX(N'; ',txt.Payload,p.p10+10)-(p.p10+10) ELSE 0 END))),N'') END AS v10,
    CASE WHEN p.p11 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p11+29,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p11+29)>=p.p11+29 THEN CHARINDEX(N'; ',txt.Payload,p.p11+29)-(p.p11+29) ELSE 0 END))),N'') END AS v11,
    CASE WHEN p.p12 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p12+13,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p12+13)>=p.p12+13 THEN CHARINDEX(N'; ',txt.Payload,p.p12+13)-(p.p12+13) ELSE 0 END))),N'') END AS v12,
    CASE WHEN p.p13 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p13+39,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p13+39)>=p.p13+39 THEN CHARINDEX(N'; ',txt.Payload,p.p13+39)-(p.p13+39) ELSE 0 END))),N'') END AS v13,
    CASE WHEN p.p14 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p14+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p14+7)>=p.p14+7 THEN CHARINDEX(N'; ',txt.Payload,p.p14+7)-(p.p14+7) ELSE 0 END))),N'') END AS v14,
    CASE WHEN p.p15 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p15+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p15+7)>=p.p15+7 THEN CHARINDEX(N'; ',txt.Payload,p.p15+7)-(p.p15+7) ELSE 0 END))),N'') END AS v15,
    CASE WHEN p.p16 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p16+6,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p16+6)>=p.p16+6 THEN CHARINDEX(N'; ',txt.Payload,p.p16+6)-(p.p16+6) ELSE 0 END))),N'') END AS v16,
    CASE WHEN p.p17 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p17+14,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p17+14)>=p.p17+14 THEN CHARINDEX(N'; ',txt.Payload,p.p17+14)-(p.p17+14) ELSE 0 END))),N'') END AS v17,
    CASE WHEN p.p18 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p18+20,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p18+20)>=p.p18+20 THEN CHARINDEX(N'; ',txt.Payload,p.p18+20)-(p.p18+20) ELSE 0 END))),N'') END AS v18,
    CASE WHEN p.p19 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p19+11,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p19+11)>=p.p19+11 THEN CHARINDEX(N'; ',txt.Payload,p.p19+11)-(p.p19+11) ELSE 0 END))),N'') END AS v19,
    CASE WHEN p.p20 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p20+8,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p20+8)>=p.p20+8 THEN CHARINDEX(N'; ',txt.Payload,p.p20+8)-(p.p20+8) ELSE 0 END))),N'') END AS v20,
    CASE WHEN p.p21 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p21+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p21+10)>=p.p21+10 THEN CHARINDEX(N'; ',txt.Payload,p.p21+10)-(p.p21+10) ELSE 0 END))),N'') END AS v21,
    CASE WHEN p.p22 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p22+21,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p22+21)>=p.p22+21 THEN CHARINDEX(N'; ',txt.Payload,p.p22+21)-(p.p22+21) ELSE 0 END))),N'') END AS v22,
    CASE WHEN p.p23 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p23+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p23+17)>=p.p23+17 THEN CHARINDEX(N'; ',txt.Payload,p.p23+17)-(p.p23+17) ELSE 0 END))),N'') END AS v23,
    CASE WHEN p.p24 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p24+13,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p24+13)>=p.p24+13 THEN CHARINDEX(N'; ',txt.Payload,p.p24+13)-(p.p24+13) ELSE 0 END))),N'') END AS v24,
    CASE WHEN p.p25 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p25+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p25+18)>=p.p25+18 THEN CHARINDEX(N'; ',txt.Payload,p.p25+18)-(p.p25+18) ELSE 0 END))),N'') END AS v25,
    CASE WHEN p.p26 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p26+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p26+18)>=p.p26+18 THEN CHARINDEX(N'; ',txt.Payload,p.p26+18)-(p.p26+18) ELSE 0 END))),N'') END AS v26,
    CASE WHEN p.p27 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p27+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p27+18)>=p.p27+18 THEN CHARINDEX(N'; ',txt.Payload,p.p27+18)-(p.p27+18) ELSE 0 END))),N'') END AS v27,
    CASE WHEN p.p28 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p28+8,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p28+8)>=p.p28+8 THEN CHARINDEX(N'; ',txt.Payload,p.p28+8)-(p.p28+8) ELSE 0 END))),N'') END AS v28,
    CASE WHEN p.p29 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p29+16,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p29+16)>=p.p29+16 THEN CHARINDEX(N'; ',txt.Payload,p.p29+16)-(p.p29+16) ELSE 0 END))),N'') END AS v29,
    CASE WHEN p.p30 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p30+19,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p30+19)>=p.p30+19 THEN CHARINDEX(N'; ',txt.Payload,p.p30+19)-(p.p30+19) ELSE 0 END))),N'') END AS v30,
    CASE WHEN p.p31 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p31+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p31+18)>=p.p31+18 THEN CHARINDEX(N'; ',txt.Payload,p.p31+18)-(p.p31+18) ELSE 0 END))),N'') END AS v31,
    CASE WHEN p.p32 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p32+12,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p32+12)>=p.p32+12 THEN CHARINDEX(N'; ',txt.Payload,p.p32+12)-(p.p32+12) ELSE 0 END))),N'') END AS v32,
    CASE WHEN p.p33 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p33+5,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p33+5)>=p.p33+5 THEN CHARINDEX(N'; ',txt.Payload,p.p33+5)-(p.p33+5) ELSE 0 END))),N'') END AS v33,
    CASE WHEN p.p34 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p34+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p34+7)>=p.p34+7 THEN CHARINDEX(N'; ',txt.Payload,p.p34+7)-(p.p34+7) ELSE 0 END))),N'') END AS v34,
    CASE WHEN p.p35 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p35+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p35+10)>=p.p35+10 THEN CHARINDEX(N'; ',txt.Payload,p.p35+10)-(p.p35+10) ELSE 0 END))),N'') END AS v35,
    CASE WHEN p.p36 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p36+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p36+10)>=p.p36+10 THEN CHARINDEX(N'; ',txt.Payload,p.p36+10)-(p.p36+10) ELSE 0 END))),N'') END AS v36,
    CASE WHEN p.p37 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p37+13,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p37+13)>=p.p37+13 THEN CHARINDEX(N'; ',txt.Payload,p.p37+13)-(p.p37+13) ELSE 0 END))),N'') END AS v37,
    CASE WHEN p.p38 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p38+20,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p38+20)>=p.p38+20 THEN CHARINDEX(N'; ',txt.Payload,p.p38+20)-(p.p38+20) ELSE 0 END))),N'') END AS v38,
    CASE WHEN p.p39 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p39+13,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p39+13)>=p.p39+13 THEN CHARINDEX(N'; ',txt.Payload,p.p39+13)-(p.p39+13) ELSE 0 END))),N'') END AS v39,
    CASE WHEN p.p40 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p40+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p40+10)>=p.p40+10 THEN CHARINDEX(N'; ',txt.Payload,p.p40+10)-(p.p40+10) ELSE 0 END))),N'') END AS v40,
    CASE WHEN p.p41 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p41+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p41+17)>=p.p41+17 THEN CHARINDEX(N'; ',txt.Payload,p.p41+17)-(p.p41+17) ELSE 0 END))),N'') END AS v41,
    CASE WHEN p.p42 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p42+19,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p42+19)>=p.p42+19 THEN CHARINDEX(N'; ',txt.Payload,p.p42+19)-(p.p42+19) ELSE 0 END))),N'') END AS v42,
    CASE WHEN p.p43 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p43+14,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p43+14)>=p.p43+14 THEN CHARINDEX(N'; ',txt.Payload,p.p43+14)-(p.p43+14) ELSE 0 END))),N'') END AS v43,
    CASE WHEN p.p44 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p44+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p44+7)>=p.p44+7 THEN CHARINDEX(N'; ',txt.Payload,p.p44+7)-(p.p44+7) ELSE 0 END))),N'') END AS v44,
    CASE WHEN p.p45 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p45+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p45+18)>=p.p45+18 THEN CHARINDEX(N'; ',txt.Payload,p.p45+18)-(p.p45+18) ELSE 0 END))),N'') END AS v45,
    CASE WHEN p.p46 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p46+19,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p46+19)>=p.p46+19 THEN CHARINDEX(N'; ',txt.Payload,p.p46+19)-(p.p46+19) ELSE 0 END))),N'') END AS v46,
    CASE WHEN p.p47 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p47+21,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p47+21)>=p.p47+21 THEN CHARINDEX(N'; ',txt.Payload,p.p47+21)-(p.p47+21) ELSE 0 END))),N'') END AS v47,
    CASE WHEN p.p48 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p48+22,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p48+22)>=p.p48+22 THEN CHARINDEX(N'; ',txt.Payload,p.p48+22)-(p.p48+22) ELSE 0 END))),N'') END AS v48,
    CASE WHEN p.p49 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p49+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p49+17)>=p.p49+17 THEN CHARINDEX(N'; ',txt.Payload,p.p49+17)-(p.p49+17) ELSE 0 END))),N'') END AS v49,
    CASE WHEN p.p50 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p50+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p50+18)>=p.p50+18 THEN CHARINDEX(N'; ',txt.Payload,p.p50+18)-(p.p50+18) ELSE 0 END))),N'') END AS v50,
    CASE WHEN p.p51 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p51+15,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p51+15)>=p.p51+15 THEN CHARINDEX(N'; ',txt.Payload,p.p51+15)-(p.p51+15) ELSE 0 END))),N'') END AS v51,
    CASE WHEN p.p52 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p52+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p52+17)>=p.p52+17 THEN CHARINDEX(N'; ',txt.Payload,p.p52+17)-(p.p52+17) ELSE 0 END))),N'') END AS v52,
    CASE WHEN p.p53 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p53+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p53+17)>=p.p53+17 THEN CHARINDEX(N'; ',txt.Payload,p.p53+17)-(p.p53+17) ELSE 0 END))),N'') END AS v53,
    CASE WHEN p.p54 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p54+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p54+10)>=p.p54+10 THEN CHARINDEX(N'; ',txt.Payload,p.p54+10)-(p.p54+10) ELSE 0 END))),N'') END AS v54,
    CASE WHEN p.p55 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p55+19,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p55+19)>=p.p55+19 THEN CHARINDEX(N'; ',txt.Payload,p.p55+19)-(p.p55+19) ELSE 0 END))),N'') END AS v55,
    CASE WHEN p.p56 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p56+33,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p56+33)>=p.p56+33 THEN CHARINDEX(N'; ',txt.Payload,p.p56+33)-(p.p56+33) ELSE 0 END))),N'') END AS v56,
    CASE WHEN p.p57 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p57+25,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p57+25)>=p.p57+25 THEN CHARINDEX(N'; ',txt.Payload,p.p57+25)-(p.p57+25) ELSE 0 END))),N'') END AS v57,
    CASE WHEN p.p58 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p58+25,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p58+25)>=p.p58+25 THEN CHARINDEX(N'; ',txt.Payload,p.p58+25)-(p.p58+25) ELSE 0 END))),N'') END AS v58,
    CASE WHEN p.p59 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p59+20,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p59+20)>=p.p59+20 THEN CHARINDEX(N'; ',txt.Payload,p.p59+20)-(p.p59+20) ELSE 0 END))),N'') END AS v59,
    CASE WHEN p.p60 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p60+21,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p60+21)>=p.p60+21 THEN CHARINDEX(N'; ',txt.Payload,p.p60+21)-(p.p60+21) ELSE 0 END))),N'') END AS v60,
    CASE WHEN p.p61 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p61+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p61+9)>=p.p61+9 THEN CHARINDEX(N'; ',txt.Payload,p.p61+9)-(p.p61+9) ELSE 0 END))),N'') END AS v61,
    CASE WHEN p.p62 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p62+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p62+7)>=p.p62+7 THEN CHARINDEX(N'; ',txt.Payload,p.p62+7)-(p.p62+7) ELSE 0 END))),N'') END AS v62,
    CASE WHEN p.p63 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p63+15,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p63+15)>=p.p63+15 THEN CHARINDEX(N'; ',txt.Payload,p.p63+15)-(p.p63+15) ELSE 0 END))),N'') END AS v63,
    CASE WHEN p.p64 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p64+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p64+17)>=p.p64+17 THEN CHARINDEX(N'; ',txt.Payload,p.p64+17)-(p.p64+17) ELSE 0 END))),N'') END AS v64,
    CASE WHEN p.p65 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p65+12,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p65+12)>=p.p65+12 THEN CHARINDEX(N'; ',txt.Payload,p.p65+12)-(p.p65+12) ELSE 0 END))),N'') END AS v65,
    CASE WHEN p.p66 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p66+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p66+9)>=p.p66+9 THEN CHARINDEX(N'; ',txt.Payload,p.p66+9)-(p.p66+9) ELSE 0 END))),N'') END AS v66,
    CASE WHEN p.p67 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p67+17,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p67+17)>=p.p67+17 THEN CHARINDEX(N'; ',txt.Payload,p.p67+17)-(p.p67+17) ELSE 0 END))),N'') END AS v67,
    CASE WHEN p.p68 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p68+13,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p68+13)>=p.p68+13 THEN CHARINDEX(N'; ',txt.Payload,p.p68+13)-(p.p68+13) ELSE 0 END))),N'') END AS v68,
    CASE WHEN p.p69 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p69+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p69+10)>=p.p69+10 THEN CHARINDEX(N'; ',txt.Payload,p.p69+10)-(p.p69+10) ELSE 0 END))),N'') END AS v69,
    CASE WHEN p.p70 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p70+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p70+9)>=p.p70+9 THEN CHARINDEX(N'; ',txt.Payload,p.p70+9)-(p.p70+9) ELSE 0 END))),N'') END AS v70,
    CASE WHEN p.p71 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p71+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p71+18)>=p.p71+18 THEN CHARINDEX(N'; ',txt.Payload,p.p71+18)-(p.p71+18) ELSE 0 END))),N'') END AS v71,
    CASE WHEN p.p72 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p72+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p72+10)>=p.p72+10 THEN CHARINDEX(N'; ',txt.Payload,p.p72+10)-(p.p72+10) ELSE 0 END))),N'') END AS v72,
    CASE WHEN p.p73 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p73+9,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p73+9)>=p.p73+9 THEN CHARINDEX(N'; ',txt.Payload,p.p73+9)-(p.p73+9) ELSE 0 END))),N'') END AS v73,
    CASE WHEN p.p74 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p74+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p74+18)>=p.p74+18 THEN CHARINDEX(N'; ',txt.Payload,p.p74+18)-(p.p74+18) ELSE 0 END))),N'') END AS v74,
    CASE WHEN p.p75 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p75+18,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p75+18)>=p.p75+18 THEN CHARINDEX(N'; ',txt.Payload,p.p75+18)-(p.p75+18) ELSE 0 END))),N'') END AS v75,
    CASE WHEN p.p76 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p76+7,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p76+7)>=p.p76+7 THEN CHARINDEX(N'; ',txt.Payload,p.p76+7)-(p.p76+7) ELSE 0 END))),N'') END AS v76,
    CASE WHEN p.p77 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p77+10,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p77+10)>=p.p77+10 THEN CHARINDEX(N'; ',txt.Payload,p.p77+10)-(p.p77+10) ELSE 0 END))),N'') END AS v77,
    CASE WHEN p.p78 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p78+11,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p78+11)>=p.p78+11 THEN CHARINDEX(N'; ',txt.Payload,p.p78+11)-(p.p78+11) ELSE 0 END))),N'') END AS v78,
    CASE WHEN p.p79 IS NOT NULL THEN NULLIF(LTRIM(RTRIM(SUBSTRING(txt.Payload,p.p79+12,CASE WHEN CHARINDEX(N'; ',txt.Payload,p.p79+12)>=p.p79+12 THEN CHARINDEX(N'; ',txt.Payload,p.p79+12)-(p.p79+12) ELSE 0 END))),N'') END AS v79
) v
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;

DROP TABLE #RS34Findings;
SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
