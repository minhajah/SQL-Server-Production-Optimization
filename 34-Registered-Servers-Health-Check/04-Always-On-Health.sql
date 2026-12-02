/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 04-Always-On-Health.sql
Purpose : Always On Health
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Always On Health
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, g.name AS AG_Name, c.database_name, a.replica_server_name, r.role_desc, a.availability_mode_desc,
 d.is_local, r.connected_state_desc, d.synchronization_state_desc, d.synchronization_health_desc, d.is_suspended,
 d.log_send_queue_size AS Log_Send_KB, d.redo_queue_size AS Redo_KB,
 CASE WHEN d.is_suspended=1 OR d.synchronization_state_desc='NOT SYNCHRONIZING' OR r.connected_state_desc='DISCONNECTED' THEN 'CRITICAL'
 WHEN d.synchronization_health_desc IS NULL THEN 'REVIEW' WHEN d.synchronization_health_desc<>'HEALTHY' OR d.log_send_queue_size>1048576 OR d.redo_queue_size>1048576 THEN 'WARNING' ELSE 'OK' END AS Status
FROM sys.dm_hadr_database_replica_states d JOIN sys.availability_groups g ON g.group_id=d.group_id
JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id
JOIN sys.availability_replicas a ON a.replica_id=d.replica_id
LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id;
-- No rows: no visible AG database states; check configuration and permissions.
