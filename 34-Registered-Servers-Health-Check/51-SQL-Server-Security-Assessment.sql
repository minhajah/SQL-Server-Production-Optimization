/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 51-SQL-Server-Security-Assessment.sql
Purpose : SQL Server Security Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: SQL Server Security Assessment
------------------------------------------------------------
SELECT r.name AS Server_Role,p.name AS Member_Name,p.type_desc,p.is_disabled FROM sys.server_role_members m JOIN sys.server_principals r ON r.principal_id=m.role_principal_id JOIN sys.server_principals p ON p.principal_id=m.member_principal_id ORDER BY r.name,p.name;
SELECT name,value_in_use FROM sys.configurations WHERE name IN ('xp_cmdshell','Ole Automation Procedures','clr enabled','Ad Hoc Distributed Queries','cross db ownership chaining','remote admin connections');
-- Database orphaned users and effective Windows group permissions require separate database/domain checks.
