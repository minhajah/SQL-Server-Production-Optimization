/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 30-AG-Synchronization-Diagnostics.sql
Purpose : Investigate AG database state, queue progress and recovery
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
-- SECTION 1: Replica state and database progress
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC,
 g.name AS AG_Name, a.replica_server_name, c.database_name,
 a.availability_mode_desc, r.role_desc, r.connected_state_desc,
 d.is_local, d.database_state_desc, d.synchronization_state_desc,
 d.synchronization_health_desc, d.is_suspended, d.suspend_reason_desc,
 d.log_send_queue_size AS Send_KB, d.log_send_rate AS Send_KB_sec,
 d.redo_queue_size AS Redo_KB, d.redo_rate AS Redo_KB_sec,
 d.last_sent_time, d.last_received_time, d.last_hardened_time, d.last_redone_time,
 d.last_commit_time, d.is_commit_participant
FROM sys.dm_hadr_database_replica_states d
JOIN sys.availability_groups g ON g.group_id=d.group_id
JOIN sys.availability_replicas a ON a.replica_id=d.replica_id AND a.group_id=d.group_id
JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id
LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id
ORDER BY g.name,c.database_name,a.replica_server_name;
-- Repeat after 30-60 seconds; async SYNCHRONIZING can be healthy. Remote visibility is limited on secondary.

------------------------------------------------------------
-- SECTION 2: Local database and log reuse state
------------------------------------------------------------

SELECT name,state_desc,recovery_model_desc,log_reuse_wait_desc
FROM sys.databases WHERE group_database_id IS NOT NULL ORDER BY name;
