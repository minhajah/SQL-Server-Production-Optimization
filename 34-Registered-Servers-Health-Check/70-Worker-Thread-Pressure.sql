/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 70-Worker-Thread-Pressure.sql
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - UAT validation pending
Frequency: Daily via 55; targeted standalone
============================================================
*/
USE master;
GO
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name, SYSUTCDATETIME() Capture_Time_UTC, q.*
FROM (
SELECT 70, CASE WHEN s.Schedulers=0 OR i.max_workers_count IS NULL THEN 'REVIEW'
 WHEN w.WaitingTasks>0 OR s.PendingTasks>0 THEN 'WARNING' ELSE 'INFO' END,
 N'Instance', CONCAT(N'Visible schedulers=',s.Schedulers,N'; current visible workers=',COALESCE(s.Workers,0),
 N'; max workers=',i.max_workers_count,N'; pending worker tasks=',COALESCE(s.PendingTasks,0),
 N'; current THREADPOOL waits=',w.WaitingTasks,N'; snapshot only; repeat under workload')
FROM sys.dm_os_sys_info i
CROSS JOIN (SELECT COUNT_BIG(*) Schedulers,SUM(CONVERT(bigint,current_workers_count)) Workers,
 SUM(CONVERT(bigint,work_queue_count)) PendingTasks FROM sys.dm_os_schedulers WHERE status='VISIBLE ONLINE') s
CROSS JOIN (SELECT COUNT_BIG(*) WaitingTasks FROM sys.dm_os_waiting_tasks WHERE wait_type='THREADPOOL') w
) q(Check_ID,Status,Item,Finding);

SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
