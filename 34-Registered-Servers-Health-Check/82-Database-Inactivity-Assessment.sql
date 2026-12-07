/*
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 82-Database-Inactivity-Assessment.sql
Type    : Read-Only Monitoring Assessment
Impact  : Low expected; runtime validation pending
Frequency: Weekly; daily snapshots preferred
*/
USE master;
GO
SET NOCOUNT ON;
DECLARE @CaptureUTC datetime2(7) = SYSUTCDATETIME();
DECLARE @ReviewDays int=30;
;WITH U AS (
 SELECT database_id,COUNT_BIG(*) AS Index_Usage_Rows,
 SUM(user_seeks) AS User_Seeks,SUM(user_scans) AS User_Scans,
 SUM(user_lookups) AS User_Lookups,SUM(user_updates) AS User_Updates
 FROM sys.dm_db_index_usage_stats GROUP BY database_id
), L AS (
 SELECT database_id,MAX(v.ActivityTime) Last_Observed_Activity_Local
 FROM sys.dm_db_index_usage_stats CROSS APPLY(VALUES(last_user_seek),(last_user_scan),(last_user_lookup),(last_user_update)) v(ActivityTime)
 GROUP BY database_id
)
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,@CaptureUTC Capture_Time_UTC,
 d.database_id,d.name Database_Name,d.create_date,d.state_desc,d.is_auto_close_on,
 d.group_database_id, i.sqlserver_start_time SQL_Start_Time_Local,
 U.Index_Usage_Rows,U.User_Seeks,U.User_Scans,U.User_Lookups,U.User_Updates,
 L.Last_Observed_Activity_Local,
 DATEDIFF(DAY,L.Last_Observed_Activity_Local,GETDATE()) Days_Since_Observed_Activity,
 CASE WHEN d.state<>0 THEN 'DATABASE_STATE_REVIEW'
 WHEN d.group_database_id IS NOT NULL THEN 'AG_DEPENDENCY_REVIEW'
 WHEN L.Last_Observed_Activity_Local>=DATEADD(DAY,-@ReviewDays,GETDATE()) THEN 'RECENT_INDEX_ACTIVITY'
 WHEN i.sqlserver_start_time>DATEADD(DAY,-@ReviewDays,GETDATE()) OR d.create_date>DATEADD(DAY,-@ReviewDays,GETDATE()) OR d.is_auto_close_on=1 THEN 'INSUFFICIENT_HISTORY'
 WHEN L.Last_Observed_Activity_Local IS NULL THEN 'NO_INDEX_ACTIVITY_OBSERVED'
 ELSE 'OLDER_INDEX_ACTIVITY_REVIEW' END Assessment
FROM sys.databases d CROSS JOIN sys.dm_os_sys_info i
LEFT JOIN U ON U.database_id=d.database_id LEFT JOIN L ON L.database_id=d.database_id
WHERE d.database_id>4 ORDER BY d.name;
