/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 31-CPU-Root-Cause-Analysis.sql
Purpose : Correlate scheduler pressure, active requests and cached CPU consumers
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
-- SECTION 1: Scheduler pressure snapshot
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC,
 scheduler_id,cpu_id,runnable_tasks_count,current_tasks_count,current_workers_count,active_workers_count,work_queue_count
FROM sys.dm_os_schedulers WHERE status='VISIBLE ONLINE' ORDER BY scheduler_id;

------------------------------------------------------------
-- SECTION 2: Active user requests
------------------------------------------------------------

SELECT TOP (30) r.session_id,DB_NAME(r.database_id) AS Database_Name,s.program_name,
 r.cpu_time AS CPU_ms,r.total_elapsed_time AS Elapsed_ms,r.logical_reads,r.wait_type,r.blocking_session_id,r.dop,
 r.query_hash
FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id=r.session_id
WHERE s.is_user_process=1 AND r.session_id<>@@SPID ORDER BY r.cpu_time DESC;

------------------------------------------------------------
-- SECTION 3: Cached CPU consumers (since compilation, not interval)
------------------------------------------------------------

SELECT TOP (30) q.query_hash,q.plan_handle,q.execution_count,q.last_execution_time,
 q.total_worker_time/1000.0 AS Total_CPU_ms,
 q.total_worker_time/1000.0/NULLIF(q.execution_count,0) AS Avg_CPU_ms,
 q.total_logical_reads,q.last_worker_time/1000.0 AS Last_CPU_ms
FROM sys.dm_exec_query_stats q ORDER BY q.total_worker_time DESC;
-- Use 10 for CPU sample and 37 for selected query text/plan. Correlate with OS/hypervisor before resizing.
