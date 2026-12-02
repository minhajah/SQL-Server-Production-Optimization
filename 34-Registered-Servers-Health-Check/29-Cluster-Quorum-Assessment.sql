/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 29-Cluster-Quorum-Assessment.sql
Purpose : Inspect WSFC quorum and membership before maintenance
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
-- SECTION 1: Quorum state
------------------------------------------------------------

SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC,
 cluster_name, quorum_type_desc, quorum_state_desc
FROM sys.dm_hadr_cluster;
-- No rows does not establish that a witness is absent or quorum is healthy.

------------------------------------------------------------
-- SECTION 2: Cluster membership and votes
------------------------------------------------------------

SELECT member_name, member_type_desc, member_state_desc, number_of_quorum_votes
FROM sys.dm_hadr_cluster_members ORDER BY member_type_desc, member_name;
-- SQL visibility is limited; verify dynamic votes and witness in Failover Cluster Manager.

------------------------------------------------------------
-- SECTION 3: Local AG readiness
------------------------------------------------------------

SELECT g.name AS AG_Name, r.role_desc, r.operational_state_desc,
 r.connected_state_desc, r.synchronization_health_desc
FROM sys.availability_groups g JOIN sys.dm_hadr_availability_replica_states r
 ON r.group_id=g.group_id WHERE r.is_local=1;
-- Never infer that shutdown is safe from these results alone.
