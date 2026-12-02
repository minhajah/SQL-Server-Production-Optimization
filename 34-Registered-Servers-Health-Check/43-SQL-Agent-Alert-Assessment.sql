/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 43-SQL-Agent-Alert-Assessment.sql
Purpose : SQL Agent Alert Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: SQL Agent Alert Assessment
------------------------------------------------------------
SELECT v.ErrorNumber, a.name AS Alert_Name,a.enabled,a.has_notification,
 CASE WHEN a.id IS NULL OR a.enabled=0 OR ISNULL(a.has_notification,0)=0 THEN 'REVIEW' ELSE 'INFO' END AS Status
FROM (VALUES(823),(824),(825)) v(ErrorNumber) LEFT JOIN msdb.dbo.sysalerts a ON a.message_id=v.ErrorNumber;
SELECT id,name,enabled,email_address FROM msdb.dbo.sysoperators;
-- Severity alerts and external monitoring may provide equivalent coverage.
