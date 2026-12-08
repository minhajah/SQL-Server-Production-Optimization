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

-- Group B: same bounded daily assessment as Script 55; original diagnostics follow.
IF OBJECT_ID('tempdb..#RS34BFindings') IS NOT NULL DROP TABLE #RS34BFindings;
CREATE TABLE #RS34BFindings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- GROUP B: Check 29
BEGIN TRY
 IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0
    INSERT #RS34BFindings VALUES (29,'INFO','Not applicable','HADR disabled; FCI-only quorum requires separate WSFC assessment');
 ELSE IF NOT EXISTS (SELECT 1 FROM sys.availability_groups)
    INSERT #RS34BFindings VALUES (29,'REVIEW','Coverage','No visible AG metadata; confirm applicability and permissions');
 ELSE BEGIN
    INSERT #RS34BFindings
    SELECT 29, CASE WHEN quorum_state=2 THEN 'CRITICAL' WHEN quorum_state=1 THEN 'INFO' ELSE 'REVIEW' END,
 CONCAT(N'Cluster: ',cluster_name), CONCAT(N'Quorum type=',quorum_type_desc,'; state=',quorum_state_desc,
 '; verify dynamic votes and witness through WSFC before maintenance') FROM sys.dm_hadr_cluster;
    IF NOT EXISTS (SELECT 1 FROM #RS34BFindings WHERE Check_ID=29)
      INSERT #RS34BFindings VALUES (29,'REVIEW','Coverage','No visible WSFC quorum row; verify topology and permissions');
    INSERT #RS34BFindings
    SELECT 29, CASE WHEN member_state_desc IN ('NODE_DOWN','FAILED') THEN 'WARNING' ELSE 'INFO' END,
 CONCAT(N'Cluster member: ',member_name), CONCAT(N'Type=',member_type_desc,'; state=',member_state_desc,'; votes=',number_of_quorum_votes)
 FROM sys.dm_hadr_cluster_members;
    IF NOT EXISTS (SELECT 1 FROM #RS34BFindings WHERE Check_ID=29)
      INSERT #RS34BFindings VALUES (29,'REVIEW','Coverage','No visible applicable rows; verify topology, permissions and role');
 END;
END TRY
BEGIN CATCH
 INSERT #RS34BFindings VALUES (29,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT @@SERVERNAME AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID,Status,Item,Finding FROM #RS34BFindings;
DROP TABLE #RS34BFindings;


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
