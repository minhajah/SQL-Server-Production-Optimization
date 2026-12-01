/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 21-Integrity-Check-Status.sql
Purpose : Integrity Check Status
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
-- SECTION 2: Integrity Check Status
------------------------------------------------------------

BEGIN TRY
    INSERT #RS34Findings
    SELECT 21, CASE WHEN DATABASEPROPERTYEX(name,'LastGoodCheckDbTime') IS NULL THEN 'REVIEW' WHEN TRY_CONVERT(datetime,DATABASEPROPERTYEX(name,'LastGoodCheckDbTime'))<DATEADD(day,-8,GETDATE()) THEN 'WARNING' ELSE 'INFO' END,name,CONCAT('Last good CHECKDB=',CONVERT(varchar(40),DATABASEPROPERTYEX(name,'LastGoodCheckDbTime')),'; version/replica dependent') FROM sys.databases WHERE state=0 AND database_id<>2;
    IF NOT EXISTS (SELECT 1 FROM #RS34Findings WHERE Check_ID=21) INSERT #RS34Findings VALUES (21,'REVIEW','Coverage','No rows returned; verify applicability, permissions and expected objects');
END TRY
BEGIN CATCH
    INSERT #RS34Findings VALUES (21,'ERROR','Check failed',ERROR_MESSAGE());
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
