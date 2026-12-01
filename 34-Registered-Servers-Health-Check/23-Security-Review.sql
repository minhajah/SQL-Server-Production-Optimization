/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 23-Security-Review.sql
Purpose : Security Review
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand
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
-- SECTION 2: Security Review
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 23, 'REVIEW',p.name,CONCAT('Type=',p.type_desc,'; disabled=',p.is_disabled,'; modified=',CONVERT(varchar(30),p.modify_date,121),'; current sysadmin membership=',CASE WHEN r.member_principal_id IS NULL THEN 'No direct membership' ELSE 'Yes' END) FROM sys.server_principals p LEFT JOIN (SELECT m.member_principal_id FROM sys.server_role_members m JOIN sys.server_principals s ON s.principal_id=m.role_principal_id WHERE s.name='sysadmin') r ON r.member_principal_id=p.principal_id WHERE p.type IN ('S','U','G') AND (r.member_principal_id IS NOT NULL OR p.sid=0x01 OR p.modify_date>=DATEADD(day,-7,GETDATE()));
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=23) INSERT #RS34Findings VALUES (23,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (23,'ERROR','Check failed',ERROR_MESSAGE());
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
