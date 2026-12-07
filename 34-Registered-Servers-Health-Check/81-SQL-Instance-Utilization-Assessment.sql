/*
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 81-SQL-Instance-Utilization-Assessment.sql
Type    : Read-Only Monitoring Assessment
Impact  : Low expected; runtime validation pending
Frequency: Weekly
*/
USE master;
GO
SET NOCOUNT ON;
DECLARE @CaptureUTC datetime2(7) = SYSUTCDATETIME();
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,
 @CaptureUTC AS Capture_Time_UTC, i.sqlserver_start_time AS SQL_Start_Time_Local,
 DATEDIFF(DAY,i.sqlserver_start_time,GETDATE()) AS SQL_Uptime_Days,
 d.User_Databases,d.Online_User_Databases,s.User_Sessions,r.Active_Requests,
 a.AG_Count,j.Enabled_Jobs,CONVERT(int,SERVERPROPERTY('IsClustered')) AS Is_Clustered,
 CASE WHEN a.AG_Count>0 OR SERVERPROPERTY('IsClustered')=1 THEN 'HA_DEPENDENCY_REVIEW'
 WHEN s.User_Sessions>0 OR r.Active_Requests>0 THEN 'SESSION_EVIDENCE_REVIEW'
 WHEN j.Enabled_Jobs>0 THEN 'JOB_DEPENDENCY_REVIEW'
 WHEN d.User_Databases=0 THEN 'NO_USER_DATABASES_OBSERVED'
 ELSE 'NO_CURRENT_SESSIONS_REVIEW' END AS Assessment
FROM sys.dm_os_sys_info i
CROSS JOIN (SELECT COUNT(*) User_Databases, COUNT(CASE WHEN state=0 THEN 1 END) Online_User_Databases FROM sys.databases WHERE database_id>4) d
CROSS JOIN (SELECT COUNT(*) User_Sessions FROM sys.dm_exec_sessions WHERE is_user_process=1 AND session_id<>@@SPID) s
CROSS JOIN (SELECT COUNT(*) Active_Requests FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id=r.session_id WHERE s.is_user_process=1 AND s.session_id<>@@SPID) r
CROSS JOIN (SELECT COUNT(*) AG_Count FROM sys.availability_groups) a
CROSS JOIN (SELECT COUNT(*) Enabled_Jobs FROM msdb.dbo.sysjobs WHERE enabled=1) j;
