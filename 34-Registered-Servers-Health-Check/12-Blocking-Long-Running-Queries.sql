/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 12-Blocking-Long-Running-Queries.sql
Purpose : Blocking Long Running Queries
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Blocking Long Running Queries
------------------------------------------------------------

SELECT TOP (50) CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, r.session_id, DB_NAME(r.database_id) AS Database_Name, r.blocking_session_id, r.total_elapsed_time AS Elapsed_MS,
 r.cpu_time AS CPU_MS, r.logical_reads, r.wait_type, r.wait_time AS Wait_MS, r.command, CONVERT(varchar(18),r.query_hash,1) AS Query_Hash,
 CASE WHEN r.blocking_session_id<>0 THEN 'WARNING' ELSE 'REVIEW' END AS Status
FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id=r.session_id
WHERE s.is_user_process=1 AND r.session_id<>@@SPID AND (r.blocking_session_id<>0 OR r.total_elapsed_time>300000)
ORDER BY CASE WHEN r.blocking_session_id<>0 THEN 0 ELSE 1 END,r.total_elapsed_time DESC;
-- No rows is a point-in-time observation, not history.
