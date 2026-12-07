/*
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 83-Application-Connection-Inventory.sql
Type    : Read-Only Monitoring Assessment
Impact  : Low expected; runtime validation pending
Frequency: Daily; repeat during business and batch windows
*/
USE master;
GO
SET NOCOUNT ON;
DECLARE @CaptureUTC datetime2(7) = SYSUTCDATETIME();
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,@CaptureUTC Capture_Time_UTC,
 s.database_id,DB_NAME(s.database_id) Session_Database,s.host_name Client_Host,s.program_name Application_Name,
 s.login_name,s.original_login_name,s.status Session_Status,COUNT_BIG(*) Session_Count,
 MIN(s.login_time) Earliest_Login_Local,MAX(s.last_request_end_time) Last_Request_End_Local,
 SUM(CONVERT(bigint,s.cpu_time)) Session_CPU_ms,SUM(s.logical_reads) Session_Logical_Reads
FROM sys.dm_exec_sessions s WHERE s.is_user_process=1 AND s.session_id<>@@SPID
GROUP BY s.database_id,s.host_name,s.program_name,s.login_name,s.original_login_name,s.status
ORDER BY Session_Count DESC;
