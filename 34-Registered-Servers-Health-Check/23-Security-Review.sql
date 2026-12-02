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

------------------------------------------------------------
-- SECTION 1: Security Review
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, p.name AS Login_Name, p.type_desc, p.is_disabled, p.modify_date,
 CASE WHEN p.sid=0x01 THEN 1 ELSE 0 END AS Is_BuiltIn_SA,
 CASE WHEN r.member_principal_id IS NULL THEN 0 ELSE 1 END AS Direct_Sysadmin
FROM sys.server_principals p LEFT JOIN (SELECT m.member_principal_id FROM sys.server_role_members m JOIN sys.server_principals s ON s.principal_id=m.role_principal_id WHERE s.name='sysadmin') r ON r.member_principal_id=p.principal_id
WHERE p.type IN ('S','U','G') AND (r.member_principal_id IS NOT NULL OR p.sid=0x01 OR p.modify_date>=DATEADD(DAY,-7,GETDATE()));
-- Metadata visibility applies; direct membership only, not effective Windows group rights.
