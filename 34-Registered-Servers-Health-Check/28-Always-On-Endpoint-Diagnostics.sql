/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 28-Always-On-Endpoint-Diagnostics.sql
Purpose : Investigate Always On replica connection failures
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On demand (Check ID 04 follow-up)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;

-- Group B: same bounded daily assessment as Script 55; original diagnostics follow.
IF OBJECT_ID('tempdb..#RS34BFindings') IS NOT NULL DROP TABLE #RS34BFindings;
CREATE TABLE #RS34BFindings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP B: Check 28
BEGIN TRY
 IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0
    INSERT #RS34BFindings VALUES (28,'INFO','Not applicable','HADR disabled; FCI-only quorum requires separate WSFC assessment');
 ELSE IF NOT EXISTS (SELECT 1 FROM sys.availability_groups)
    INSERT #RS34BFindings VALUES (28,'REVIEW','Coverage','No visible AG metadata; confirm applicability and permissions');
 ELSE BEGIN
    INSERT #RS34BFindings
    SELECT 28, CASE WHEN e.endpoint_id IS NULL THEN 'REVIEW'
 WHEN e.state_desc <> 'STARTED' THEN 'CRITICAL'
 WHEN t.port IS NULL THEN 'REVIEW' ELSE 'INFO' END,
 CONCAT(N'HADR endpoint: ',COALESCE(e.name,N'<not visible>')),
 CONCAT(N'State=',COALESCE(e.state_desc,'UNKNOWN'),'; port=',t.port,
 '; authentication=',e.connection_auth_desc,'; encryption=',e.encryption_algorithm_desc,
 '; port must match configured replica URL; no network reachability test performed')
FROM (VALUES (1)) x(n)
LEFT JOIN sys.database_mirroring_endpoints e ON 1=1
LEFT JOIN sys.tcp_endpoints t ON t.endpoint_id=e.endpoint_id;
    IF NOT EXISTS (SELECT 1 FROM #RS34BFindings WHERE Check_ID=28)
      INSERT #RS34BFindings VALUES (28,'REVIEW','Coverage','No visible applicable rows; verify topology, permissions and role');
 END;
END TRY
BEGIN CATCH
 INSERT #RS34BFindings VALUES (28,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM #RS34BFindings;
DROP TABLE #RS34BFindings;


------------------------------------------------------------
-- SECTION 1: Local instance and HADR endpoint configuration
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSUTCDATETIME() AS Capture_Time_UTC,
       CAST(SERVERPROPERTY('IsHadrEnabled') AS int) AS HADR_Enabled,
       e.name AS Endpoint_Name, e.state_desc AS Endpoint_State,
       t.port AS Endpoint_Port, e.role_desc, e.connection_auth_desc,
       e.encryption_algorithm_desc
FROM (VALUES (1)) AS anchor(n)
LEFT JOIN sys.database_mirroring_endpoints AS e ON 1 = 1
LEFT JOIN sys.tcp_endpoints AS t ON e.endpoint_id = t.endpoint_id;
-- NULL endpoint metadata: check configuration and permissions.

------------------------------------------------------------
-- SECTION 2: Replica addresses and last connection errors
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       g.name AS AG_Name, a.replica_server_name, a.endpoint_url,
       a.availability_mode_desc, a.failover_mode_desc, a.session_timeout,
       r.is_local, r.role_desc, r.connected_state_desc,
       r.operational_state_desc, r.synchronization_health_desc,
       r.last_connect_error_number, r.last_connect_error_description,
       r.last_connect_error_timestamp,
       CASE WHEN r.connected_state_desc = 'DISCONNECTED' THEN 'CRITICAL'
            WHEN r.connected_state_desc IS NULL THEN 'REVIEW'
            ELSE 'INFO' END AS Status
FROM sys.availability_groups AS g
JOIN sys.availability_replicas AS a ON g.group_id = a.group_id
LEFT JOIN sys.dm_hadr_availability_replica_states AS r
  ON r.group_id = a.group_id AND r.replica_id = a.replica_id
ORDER BY g.name, a.replica_server_name;
-- On secondary replicas only local runtime state is normally visible.
-- Last connection errors may be historical; compare timestamps and current state.

------------------------------------------------------------
-- SECTION 3: Database synchronization and suspension details
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       g.name AS AG_Name, c.database_name, a.replica_server_name,
       d.is_local, d.database_state_desc, d.synchronization_state_desc,
       d.synchronization_health_desc, d.is_suspended, d.suspend_reason_desc,
       d.log_send_queue_size AS Log_Send_KB, d.log_send_rate AS Log_Send_KB_sec,
       d.redo_queue_size AS Redo_KB, d.redo_rate AS Redo_KB_sec,
       d.last_sent_time, d.last_received_time, d.last_hardened_time,
       d.last_redone_time, d.last_commit_time
FROM sys.dm_hadr_database_replica_states AS d
JOIN sys.availability_groups AS g ON g.group_id = d.group_id
JOIN sys.availability_databases_cluster AS c ON c.group_database_id = d.group_database_id
JOIN sys.availability_replicas AS a ON a.replica_id = d.replica_id AND a.group_id = d.group_id
ORDER BY g.name, c.database_name, a.replica_server_name;

------------------------------------------------------------
-- SECTION 4: Active mirroring transport connections
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       m.connection_id, m.connect_time, m.login_state_desc,
       c.client_net_address, c.client_tcp_port,
       c.local_net_address, c.local_tcp_port
FROM sys.dm_db_mirroring_connections AS m
LEFT JOIN sys.dm_exec_connections AS c ON c.connection_id = m.connection_id;
-- Addresses may be NULL if transport is not represented in dm_exec_connections.
-- Existing connections do not prove connectivity for every peer or direction.

------------------------------------------------------------
-- SECTION 5: Explicit endpoint permission inventory
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       e.name AS Endpoint_Name, p.name AS Principal_Name,
       sp.permission_name, sp.state_desc AS Permission_State
FROM sys.database_mirroring_endpoints AS e
JOIN sys.server_permissions AS sp ON sp.class_desc = 'ENDPOINT'
    AND sp.major_id = e.endpoint_id
LEFT JOIN sys.server_principals AS p ON p.principal_id = sp.grantee_principal_id
ORDER BY e.name, p.name, sp.permission_name;
-- Explicit grants/denials only; not effective permissions or proof of authentication.
-- Run Windows network tests from both actual replica hosts (see README).
-- No rows in any section are not proof of health; check applicability/visibility.
