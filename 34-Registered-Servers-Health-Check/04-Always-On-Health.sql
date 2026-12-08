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

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
    SYSUTCDATETIME() AS Capture_Time_UTC, g.name AS AG_Name, c.database_name, a.replica_server_name,
    r.role_desc, a.availability_mode_desc, d.is_local, r.connected_state_desc,
    d.synchronization_state_desc, d.synchronization_health_desc, d.is_suspended,
    d.log_send_queue_size AS Log_Send_KB, d.redo_queue_size AS Redo_KB,
    CASE
        WHEN d.is_suspended = 1 OR r.connected_state_desc = 'DISCONNECTED'
          OR d.synchronization_state_desc = 'NOT SYNCHRONIZING'
          OR d.database_state_desc IN ('SUSPECT','RECOVERY_PENDING','EMERGENCY') THEN 'CRITICAL'
        WHEN r.role_desc IS NULL OR r.role_desc = 'RESOLVING'
          OR d.synchronization_health_desc IS NULL OR d.synchronization_state_desc IS NULL THEN 'REVIEW'
        WHEN d.synchronization_health_desc <> 'HEALTHY'
          OR (a.availability_mode_desc = 'SYNCHRONOUS_COMMIT' AND r.role_desc = 'SECONDARY' AND d.synchronization_state_desc <> 'SYNCHRONIZED')
          OR d.log_send_queue_size > 1048576 OR d.redo_queue_size > 1048576 THEN 'WARNING'
        ELSE 'OK' END AS Status,
    CASE WHEN d.is_suspended=1 THEN 'DATA_SUSPENDED'
        WHEN r.connected_state_desc='DISCONNECTED' THEN 'REPLICA_DISCONNECTED'
        WHEN d.database_state_desc IN ('SUSPECT','RECOVERY_PENDING','EMERGENCY') THEN 'DATABASE_STATE'
        WHEN d.synchronization_state_desc='NOT SYNCHRONIZING' THEN 'NOT_SYNCHRONIZING'
        WHEN r.role_desc IS NULL OR r.role_desc='RESOLVING' OR d.synchronization_health_desc IS NULL OR d.synchronization_state_desc IS NULL THEN 'STATE_UNCERTAIN'
        WHEN d.log_send_queue_size>1048576 THEN 'SEND_QUEUE'
        WHEN d.redo_queue_size>1048576 THEN 'REDO_QUEUE'
        WHEN d.synchronization_health_desc<>'HEALTHY' OR (a.availability_mode_desc='SYNCHRONOUS_COMMIT' AND r.role_desc='SECONDARY' AND d.synchronization_state_desc<>'SYNCHRONIZED') THEN 'SYNC_HEALTH'
        ELSE 'HEALTHY' END AS Issue_Type, d.suspend_reason_desc, d.database_state_desc,
    d.log_send_rate AS Send_KB_per_sec, d.redo_rate AS Redo_KB_per_sec,
    CONVERT(decimal(19,1),d.log_send_queue_size*1.0/NULLIF(d.log_send_rate,0)) AS Send_ETA_sec,
    CONVERT(decimal(19,1),d.redo_queue_size*1.0/NULLIF(d.redo_rate,0)) AS Redo_ETA_sec,
    r.last_connect_error_number, r.last_connect_error_timestamp,
    r.last_connect_error_description, a.endpoint_url
FROM sys.dm_hadr_database_replica_states d
    JOIN sys.availability_groups g ON g.group_id=d.group_id
    JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id AND c.group_id=d.group_id
    JOIN sys.availability_replicas a ON a.replica_id=d.replica_id AND a.group_id=d.group_id
    LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id;
-- No visible rows is not proof of good health. Check Script 28 for replica-only states.
-- ETA is queue/rate, not a guaranteed recovery time. Remote data may be stale.

-- Group B: expected database runtime evidence absent for visible replicas.
    SELECT @@SERVERNAME AS Server_Name, 4 AS Check_ID,'REVIEW' AS Status,CONCAT(g.name,'/',c.database_name,'/',a.replica_server_name) AS Item,
      CONCAT('Role=',COALESCE(r.role_desc,'UNKNOWN'),'; sync=; mode=',a.availability_mode_desc,
      '; send KB=; redo KB=; local=',r.is_local,'; issue=MISSING_RUNTIME_EVIDENCE; connected=',COALESCE(r.connected_state_desc,'UNKNOWN')) AS Finding
    FROM sys.availability_groups g
    JOIN sys.availability_databases_cluster c ON c.group_id=g.group_id
    JOIN sys.availability_replicas a ON a.group_id=g.group_id
    JOIN sys.dm_hadr_availability_replica_states r ON r.group_id=a.group_id AND r.replica_id=a.replica_id
    WHERE a.availability_mode_desc<>'CONFIGURATION_ONLY'
      AND NOT EXISTS (SELECT 1 FROM sys.dm_hadr_database_replica_states d WHERE d.group_id=g.group_id AND d.replica_id=a.replica_id AND d.group_database_id=c.group_database_id);
