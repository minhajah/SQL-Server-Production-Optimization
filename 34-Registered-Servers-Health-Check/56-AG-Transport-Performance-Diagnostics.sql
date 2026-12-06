-- Module 34 | 56 | On-demand. Two snapshots, 10 seconds apart; no permanent objects.
SET NOCOUNT ON;
IF ISNULL(CONVERT(int,SERVERPROPERTY('IsHadrEnabled')),0) <> 1 BEGIN SELECT 'HADR disabled' AS Status; RETURN; END;
SELECT wait_type, waiting_tasks_count, wait_time_ms, signal_wait_time_ms INTO #W FROM sys.dm_os_wait_stats WHERE wait_type LIKE 'HADR%' OR wait_type IN ('DBMIRROR_SEND','WRITELOG','ASYNC_NETWORK_IO');
SELECT object_name,counter_name,instance_name,cntr_type,cntr_value INTO #P FROM sys.dm_os_performance_counters WHERE object_name LIKE '%:Availability Replica%' OR object_name LIKE '%:Database Replica%';
DECLARE @Start datetime2 = SYSDATETIME();
WAITFOR DELAY '00:00:10';
DECLARE @Seconds decimal(18,3)=DATEDIFF_BIG(millisecond,@Start,SYSDATETIME())/1000.0;
SELECT @@SERVERNAME AS ServerName,w.wait_type,w.waiting_tasks_count-b.waiting_tasks_count AS TasksDelta,w.wait_time_ms-b.wait_time_ms AS WaitMsDelta,w.signal_wait_time_ms-b.signal_wait_time_ms AS SignalMsDelta FROM sys.dm_os_wait_stats w JOIN #W b ON w.wait_type=b.wait_type WHERE w.wait_time_ms>b.wait_time_ms AND w.waiting_tasks_count>=b.waiting_tasks_count ORDER BY WaitMsDelta DESC;
SELECT @@SERVERNAME AS ServerName,p.object_name,p.counter_name,p.instance_name,p.cntr_type,p.cntr_value AS RawValue,CASE WHEN p.cntr_type=272696576 AND p.cntr_value>=b.cntr_value THEN CONVERT(decimal(28,2),(p.cntr_value-b.cntr_value)/NULLIF(@Seconds,0)) END AS SampledRate FROM sys.dm_os_performance_counters p JOIN #P b ON p.object_name=b.object_name AND p.counter_name=b.counter_name AND p.instance_name=b.instance_name AND p.cntr_type=b.cntr_type ORDER BY p.object_name,p.instance_name,p.counter_name;
SELECT @@SERVERNAME AS ServerName,ag.name AS AGName,adc.database_name,ar.replica_server_name,d.is_local,d.synchronization_state_desc,d.log_send_queue_size AS SendQueueKB,d.log_send_rate AS SendKBsec,d.redo_queue_size AS RedoQueueKB,d.redo_rate AS RedoKBsec FROM sys.dm_hadr_database_replica_states d JOIN sys.availability_groups ag ON d.group_id=ag.group_id JOIN sys.availability_replicas ar ON d.replica_id=ar.replica_id JOIN sys.availability_databases_cluster adc ON d.group_database_id=adc.group_database_id ORDER BY d.log_send_queue_size DESC;
DROP TABLE #W; DROP TABLE #P;
