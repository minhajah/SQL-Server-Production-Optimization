USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 04: Always-On-Health
BEGIN TRY
IF CAST(SERVERPROPERTY('IsHadrEnabled') AS int)=0 INSERT #RS31Findings VALUES (4,'INFO','AG','HADR not enabled'); ELSE BEGIN
INSERT #RS31Findings SELECT 4, CASE WHEN d.is_suspended=1 OR d.synchronization_state_desc='NOT SYNCHRONIZING' OR r.connected_state_desc='DISCONNECTED' THEN 'CRITICAL' WHEN d.synchronization_health_desc<>'HEALTHY' OR d.log_send_queue_size>1048576 OR d.redo_queue_size>1048576 THEN 'WARNING' ELSE 'OK' END, CONCAT(g.name,'/',c.database_name,'/',a.replica_server_name), CONCAT('Role=',r.role_desc,'; sync=',d.synchronization_state_desc,'; mode=',a.availability_mode_desc,'; send KB=',d.log_send_queue_size,'; redo KB=',d.redo_queue_size,'; local=',d.is_local) FROM sys.dm_hadr_database_replica_states d JOIN sys.availability_groups g ON g.group_id=d.group_id JOIN sys.availability_databases_cluster c ON c.group_database_id=d.group_database_id JOIN sys.availability_replicas a ON a.replica_id=d.replica_id LEFT JOIN sys.dm_hadr_availability_replica_states r ON r.replica_id=d.replica_id AND r.group_id=d.group_id;
END;
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=4) INSERT #RS31Findings VALUES (4,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (4,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
