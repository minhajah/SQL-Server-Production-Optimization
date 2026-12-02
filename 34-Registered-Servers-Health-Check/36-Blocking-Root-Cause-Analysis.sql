/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 36-Blocking-Root-Cause-Analysis.sql
Purpose : Identify blocking relationships including sleeping blockers and open transactions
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
-- SECTION 1: Blocked requests and blocker sessions
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC,
 r.session_id AS Blocked_Session,r.blocking_session_id AS Blocker,DB_NAME(r.database_id) AS Database_Name,
 r.wait_type,r.wait_time,r.wait_resource,b.status AS Blocker_Status,b.open_transaction_count,
 b.login_name,b.host_name,b.program_name,br.blocking_session_id AS Blocker_Blocked_By
FROM sys.dm_exec_requests r LEFT JOIN sys.dm_exec_sessions b ON b.session_id=r.blocking_session_id
LEFT JOIN sys.dm_exec_requests br ON br.session_id=r.blocking_session_id
WHERE r.blocking_session_id<>0 AND r.session_id<>@@SPID ORDER BY r.wait_time DESC;
-- Negative blocker IDs represent special engine conditions, not killable sessions.

------------------------------------------------------------
-- SECTION 2: Open user transactions including sleeping sessions
------------------------------------------------------------

SELECT TOP (50) s.session_id,s.status,s.login_name,s.host_name,s.program_name,s.open_transaction_count,
 a.transaction_begin_time,a.transaction_type,a.transaction_state,s.last_request_end_time
FROM sys.dm_exec_sessions s JOIN sys.dm_tran_session_transactions t ON t.session_id=s.session_id
JOIN sys.dm_tran_active_transactions a ON a.transaction_id=t.transaction_id
WHERE s.is_user_process=1 AND s.session_id<>@@SPID ORDER BY a.transaction_begin_time;
-- Follow blocker chains using section 1; verify owner and business impact. Never kill automatically.
