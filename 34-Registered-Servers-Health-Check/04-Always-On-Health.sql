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
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

------------------------------------------------------------
-- SECTION 1: Assessment Data Structure
------------------------------------------------------------

IF OBJECT_ID('tempdb..#RS34Findings') IS NOT NULL
    DROP TABLE #RS34Findings;

CREATE TABLE #RS34Findings
(
    Check_ID INT,
    Status VARCHAR(12),
    Item NVARCHAR(512),
    Finding NVARCHAR(4000)
);

------------------------------------------------------------
-- SECTION 2: Always On Health
------------------------------------------------------------

BEGIN TRY
IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0 INSERT #RS34Findings VALUES (4,'INFO','AG','HADR not enabled'); ELSE BEGIN
    INSERT #RS34Findings
    SELECT 4, CASE WHEN d.is_suspended=1 OR d.synchronization_state_desc='NOT SYNCHRONIZING' OR r.connected_state_desc='DISCONNECTED' THEN 'CRITICAL' WHEN d.synchronization_health_desc<>'HEALTHY' OR d.log_send_queue_size>1048576 OR d.redo_queue_size>1048576 THEN 'WARNING' ELSE 'OK' END, CONCAT(g.name,'/',c.database_name,'/',a.replica_server_name), CONCAT('Role=',r.role_desc,'; sync=',d.synchronization_state_desc,'; mode=',a.availability_mode_desc,'; send KB=',d.log_send_queue_size,'; redo KB=',d.redo_queue_size,'; local=',d.is_local) FROM sys.dm_hadr_database_replica_states d JOIN sys.availability_groups g ON g.group_id=d.group_id JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id JOIN sys.availability_replicas a ON a.replica_id=d.replica_id LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id;
END;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=4) INSERT #RS34Findings VALUES (4,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (4,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;

------------------------------------------------------------
-- SECTION 3: Final Result
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS NVARCHAR(128)) AS Server_Name,
       SYSUTCDATETIME() AS Capture_Time_UTC, Check_ID, Status, Item, Finding
FROM #RS34Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;

DROP TABLE #RS34Findings;
SET LOCK_TIMEOUT -1;
SET DEADLOCK_PRIORITY NORMAL;
