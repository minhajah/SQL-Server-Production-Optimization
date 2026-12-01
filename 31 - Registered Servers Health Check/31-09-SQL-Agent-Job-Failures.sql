USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 09: SQL-Agent-Job-Failures
BEGIN TRY
INSERT #RS31Findings SELECT 9, 'WARNING',j.name,CONCAT('Failed run date=',h.run_date,'; time=',h.run_time,'; message=',LEFT(h.message,1500)) FROM msdb.dbo.sysjobhistory h JOIN msdb.dbo.sysjobs j ON j.job_id=h.job_id WHERE h.step_id=0 AND h.run_status=0 AND h.run_date>=CONVERT(int,CONVERT(char(8),DATEADD(day,-1,GETDATE()),112)) AND msdb.dbo.agent_datetime(h.run_date,h.run_time)>=DATEADD(hour,-24,GETDATE());
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=9) INSERT #RS31Findings VALUES (9,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (9,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
