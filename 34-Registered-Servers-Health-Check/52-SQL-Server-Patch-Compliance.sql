/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 52-SQL-Server-Patch-Compliance.sql
Purpose : SQL Server Patch Compliance
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: SQL Server Patch Compliance
------------------------------------------------------------
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS Product_Version,CONVERT(nvarchar(128),SERVERPROPERTY('ProductLevel')) AS Product_Level,CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateLevel')) AS CU_Level,CONVERT(nvarchar(128),SERVERPROPERTY('ProductUpdateReference')) AS KB_Reference,CONVERT(nvarchar(128),SERVERPROPERTY('Edition')) AS Edition;
-- Compare against the approved build baseline and current Microsoft build list; no hardcoded CU or compliance claim.
