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

-- Group B: same bounded daily assessment as Script 55; original diagnostics follow.
IF OBJECT_ID('tempdb..#RS34BFindings') IS NOT NULL DROP TABLE #RS34BFindings;
CREATE TABLE #RS34BFindings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP B: Check 50
BEGIN TRY
 IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0
    INSERT #RS34BFindings VALUES (50,'INFO','Not applicable','HADR disabled; FCI-only quorum requires separate WSFC assessment');
 ELSE IF NOT EXISTS (SELECT 1 FROM sys.availability_groups)
    INSERT #RS34BFindings VALUES (50,'REVIEW','Coverage','No visible AG metadata; confirm applicability and permissions');
 ELSE BEGIN
    INSERT #RS34BFindings
    SELECT 50, CASE WHEN c.is_database_joined=0 THEN 'WARNING'
 WHEN c.is_database_joined IS NULL OR c.is_failover_ready IS NULL THEN 'REVIEW'
 WHEN a.availability_mode_desc='SYNCHRONOUS_COMMIT' AND c.is_failover_ready=0 THEN 'WARNING'
 ELSE 'INFO' END,
 CONCAT(g.name,'/',d.database_name,'/',a.replica_server_name),
 CONCAT(N'Mode=',a.availability_mode_desc,'; joined=',c.is_database_joined,'; failover ready=',c.is_failover_ready,
 '; cluster metadata only; verify target role, synchronization, quorum and application readiness')
 FROM sys.availability_groups g
 JOIN sys.availability_replicas a ON a.group_id=g.group_id
 JOIN sys.availability_databases_cluster d ON d.group_id=g.group_id
 JOIN sys.dm_hadr_availability_replica_states r ON r.group_id=a.group_id AND r.replica_id=a.replica_id
 LEFT JOIN sys.dm_hadr_database_replica_cluster_states c ON c.replica_id=a.replica_id AND c.group_database_id=d.group_database_id
 WHERE r.role_desc='SECONDARY';
    IF NOT EXISTS (SELECT 1 FROM #RS34BFindings WHERE Check_ID=50)
      INSERT #RS34BFindings VALUES (50,'REVIEW','Coverage','No visible applicable rows; verify topology, permissions and role');
 END;
END TRY
BEGIN CATCH
 INSERT #RS34BFindings VALUES (50,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM #RS34BFindings;
DROP TABLE #RS34BFindings;

------------------------------------------------------------
-- SECTION 1: AG Failover Readiness
------------------------------------------------------------
SELECT g.name AS AG_Name,a.replica_server_name,a.availability_mode_desc,a.failover_mode_desc,r.role_desc,r.connected_state_desc,c.database_name,c.is_failover_ready,d.synchronization_state_desc,d.is_suspended
FROM sys.availability_groups g JOIN sys.availability_replicas a ON a.group_id=g.group_id LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=a.replica_id AND r.group_id=g.group_id
LEFT JOIN sys.dm_hadr_database_replica_cluster_states c ON c.replica_id=a.replica_id
LEFT JOIN sys.dm_hadr_database_replica_states d ON d.replica_id=a.replica_id AND d.group_database_id=c.group_database_id;
-- Run on primary. Verify all expected databases, synchronous commit, quorum and application readiness. Never authorizes failover.
