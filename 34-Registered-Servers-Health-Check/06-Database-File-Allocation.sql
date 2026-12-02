/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 06-Database-File-Allocation.sql
Purpose : Database File Allocation
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: On Demand
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Database File Allocation
------------------------------------------------------------

SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, DB_NAME(database_id) AS Database_Name, name AS Logical_File, type_desc, physical_name,
 CAST(size/128.0 AS decimal(19,2)) AS Allocated_MB, max_size AS Max_Pages, growth AS Growth_Value, is_percent_growth
FROM sys.master_files;
