/*
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 86-SQL-Instance-Decommissioning-Readiness.sql
Type    : Read-Only Monitoring Assessment
Impact  : Low expected; runtime validation pending
Frequency: On demand
*/
USE master;
GO
SET NOCOUNT ON;
DECLARE @CaptureUTC datetime2(7) = SYSUTCDATETIME();
-- Evidence only. No result authorizes shutdown or removal.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,@CaptureUTC Capture_Time_UTC,
 v.Dependency_Type,v.Observed_Count,
 CASE WHEN v.Observed_Count>0 THEN 'DEPENDENCY_REVIEW' ELSE 'NONE_VISIBLE_NOT_PROOF' END Assessment
FROM (VALUES
 ('USER_DATABASES',(SELECT COUNT(*) FROM sys.databases WHERE database_id>4)),
 ('AVAILABILITY_GROUPS',(SELECT COUNT(*) FROM sys.availability_groups)),
 ('FAILOVER_CLUSTER_INSTANCE',CONVERT(int,SERVERPROPERTY('IsClustered'))),
 ('DATABASE_MIRRORING',(SELECT COUNT(*) FROM sys.database_mirroring WHERE mirroring_guid IS NOT NULL)),
 ('REPLICATION_DATABASE_FLAGS',(SELECT COUNT(*) FROM sys.databases WHERE is_published=1 OR is_subscribed=1 OR is_merge_published=1 OR is_distributor=1)),
 ('LOG_SHIPPING_PRIMARY',(SELECT COUNT(*) FROM msdb.dbo.log_shipping_primary_databases)),
 ('LOG_SHIPPING_SECONDARY',(SELECT COUNT(*) FROM msdb.dbo.log_shipping_secondary_databases)),
 ('LINKED_SERVERS_OUTBOUND',(SELECT COUNT(*) FROM sys.servers WHERE is_linked=1)),
 ('ENABLED_AGENT_JOBS',(SELECT COUNT(*) FROM msdb.dbo.sysjobs WHERE enabled=1)),
 ('USER_SESSIONS',(SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE is_user_process=1 AND session_id<>@@SPID)),
 ('USER_DEFINED_SERVER_ENDPOINTS',(SELECT COUNT(*) FROM sys.endpoints WHERE is_admin_endpoint=0 AND endpoint_id>4))
) v(Dependency_Type,Observed_Count);
