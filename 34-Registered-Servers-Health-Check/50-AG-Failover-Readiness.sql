/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 50-AG-Failover-Readiness.sql
Purpose : AG Failover Readiness
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: AG Failover Readiness
------------------------------------------------------------
SELECT g.name AS AG_Name,a.replica_server_name,a.availability_mode_desc,a.failover_mode_desc,r.role_desc,r.connected_state_desc,c.database_name,c.is_failover_ready,d.synchronization_state_desc,d.is_suspended
FROM sys.availability_groups g JOIN sys.availability_replicas a ON a.group_id=g.group_id LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=a.replica_id AND r.group_id=g.group_id
LEFT JOIN sys.dm_hadr_database_replica_cluster_states c ON c.replica_id=a.replica_id
LEFT JOIN sys.dm_hadr_database_replica_states d ON d.replica_id=a.replica_id AND d.group_database_id=c.group_database_id;
-- Run on primary. Verify all expected databases, synchronous commit, quorum and application readiness. Never authorizes failover.
