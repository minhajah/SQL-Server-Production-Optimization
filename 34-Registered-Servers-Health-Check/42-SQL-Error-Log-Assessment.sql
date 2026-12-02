/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 42-SQL-Error-Log-Assessment.sql
Purpose : SQL Error Log Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: Daily / on demand
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: SQL Error Log Assessment
------------------------------------------------------------
DECLARE @RS42Inventory TABLE (ArchiveNumber int, LogDate datetime, LogSizeBytes bigint);
INSERT @RS42Inventory EXEC master.sys.sp_enumerrorlogs @p1=1;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, 42 AS Check_ID, q.* FROM (
SELECT CASE WHEN LogSizeBytes IS NULL OR LogSizeBytes<0 THEN 'REVIEW' WHEN LogSizeBytes>=10737418240 THEN 'CRITICAL' WHEN LogSizeBytes>=104857600 THEN 'WARNING' ELSE 'INFO' END AS Status,
 CONCAT('SQL error log archive ',ArchiveNumber) AS Item,
 CONCAT('Size bytes=',LogSizeBytes,'; log date=',LogDate,'; metadata only; verify retention and disk headroom') AS Finding
FROM @RS42Inventory
) q;
