/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 46-Statistics-Health-Assessment.sql
Purpose : Statistics Health Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Statistics Health Assessment
------------------------------------------------------------
-- Run in the selected user database (change the SSMS database dropdown after USE master).
-- Explicit database parameter avoids accidental cross-database scans.
DECLARE @Database sysname=NULL; -- Set to the affected database.
IF @Database IS NULL OR NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=@Database AND state=0 AND database_id>4) BEGIN SELECT 'REVIEW: specify an online user database' AS Finding; RETURN; END;
DECLARE @sql nvarchar(max)=N'USE '+QUOTENAME(@Database)+N'; SELECT TOP (200) DB_NAME() AS Database_Name,OBJECT_SCHEMA_NAME(s.object_id) AS Schema_Name,OBJECT_NAME(s.object_id) AS Table_Name,s.name AS Statistics_Name,p.last_updated,p.rows,p.rows_sampled,p.modification_counter,s.no_recompute FROM sys.stats s JOIN sys.tables t ON t.object_id=s.object_id OUTER APPLY sys.dm_db_stats_properties(s.object_id,s.stats_id) p ORDER BY p.modification_counter DESC;';
EXEC sys.sp_executesql @sql;
