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

------------------------------------------------------------
-- SECTION 1: Integrity Check Status
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, name AS Database_Name, TRY_CONVERT(datetime,DATABASEPROPERTYEX(name,'LastGoodCheckDbTime')) AS Last_Good_CheckDB,
 CASE WHEN TRY_CONVERT(datetime,DATABASEPROPERTYEX(name,'LastGoodCheckDbTime')) IS NULL THEN 'REVIEW'
 WHEN TRY_CONVERT(datetime,DATABASEPROPERTYEX(name,'LastGoodCheckDbTime'))<DATEADD(DAY,-8,GETDATE()) THEN 'WARNING' ELSE 'INFO' END AS Status
FROM sys.databases WHERE state=0 AND database_id<>2;
-- Local database property only; example threshold.
