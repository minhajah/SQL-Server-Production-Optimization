USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
IF OBJECT_ID('tempdb..#RS31Findings') IS NOT NULL DROP TABLE #RS31Findings;
CREATE TABLE #RS31Findings (Check_ID int, Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
-- 20: Maintenance-Job-Status
BEGIN TRY
INSERT #RS31Findings SELECT 20, 'REVIEW',j.name,CONCAT('Enabled=',j.enabled,'; last outcome=',h.run_status,'; last date=',h.run_date,'; name-based candidate only') FROM msdb.dbo.sysjobs j OUTER APPLY (SELECT TOP (1) run_status,run_date FROM msdb.dbo.sysjobhistory h WHERE h.job_id=j.job_id AND h.step_id=0 ORDER BY instance_id DESC) h WHERE j.name LIKE '%Index%' OR j.name LIKE '%Integrity%' OR j.name LIKE '%CHECKDB%' OR j.name LIKE '%Maintenance%';
IF NOT EXISTS (SELECT 1 FROM #RS31Findings WHERE Check_ID=20) INSERT #RS31Findings VALUES (20,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
INSERT #RS31Findings VALUES (20,'ERROR','Check failed',ERROR_MESSAGE());
END CATCH;
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name,
       SYSDATETIMEOFFSET() AS Capture_Time, Check_ID, Status, Item, Finding
FROM #RS31Findings
ORDER BY CASE Status WHEN 'ERROR' THEN 0 WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'REVIEW' THEN 3 ELSE 4 END, Check_ID, Item;
DROP TABLE #RS31Findings;
SET LOCK_TIMEOUT -1;
