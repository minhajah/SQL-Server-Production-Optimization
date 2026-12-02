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

;WITH Q AS (
    SELECT r.session_id,DB_NAME(r.database_id) AS Database_Name,s.program_name,
           r.blocking_session_id,r.total_elapsed_time,r.cpu_time,r.logical_reads,r.wait_type,r.wait_time,r.command,
           r.open_transaction_count,CONVERT(varchar(18),r.query_hash,1) AS Query_Hash,
           CASE WHEN EXISTS (SELECT 1 FROM sys.dm_exec_requests x WHERE x.blocking_session_id=r.session_id) THEN 1 ELSE 0 END AS Is_Blocker,
           CASE WHEN r.command='WAITFOR' AND r.wait_type='WAITFOR'
                 AND EXISTS (SELECT 1 FROM msdb.dbo.cdc_jobs j WHERE j.job_type='capture' AND j.database_id=r.database_id
                     AND s.program_name LIKE 'SQLAgent - TSQL JobStep (Job '+CONVERT(varchar(34),CONVERT(binary(16),j.job_id),1)+' : Step %') THEN 1 ELSE 0 END AS CDC_Capture
    FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id=r.session_id
    WHERE s.is_user_process=1 AND r.session_id<>@@SPID
      AND (r.blocking_session_id<>0 OR r.total_elapsed_time>300000 OR EXISTS (SELECT 1 FROM sys.dm_exec_requests x WHERE x.blocking_session_id=r.session_id))
), C AS (
    SELECT *, CASE WHEN blocking_session_id<>0 OR Is_Blocker=1 THEN 'WARNING'
          WHEN CDC_Capture=1 AND open_transaction_count=0 THEN 'INFO' ELSE 'REVIEW' END AS Status FROM Q
)
SELECT TOP (50) CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, * FROM C ORDER BY CASE Status WHEN 'WARNING' THEN 0 WHEN 'REVIEW' THEN 1 ELSE 2 END,total_elapsed_time DESC;
