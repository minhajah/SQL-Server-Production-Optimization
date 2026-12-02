/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 47-Index-Health-Assessment.sql
Purpose : Index Health Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Index Health Assessment
------------------------------------------------------------
DECLARE @Database sysname=NULL; -- Set to the affected database.
IF @Database IS NULL OR NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=@Database AND state=0 AND database_id>4) BEGIN SELECT 'REVIEW: specify an online user database' AS Finding; RETURN; END;
DECLARE @sql nvarchar(max)=N'USE '+QUOTENAME(@Database)+N'; SELECT TOP (200) OBJECT_SCHEMA_NAME(i.object_id) AS Schema_Name,OBJECT_NAME(i.object_id) AS Table_Name,i.name,i.type_desc,i.is_disabled,i.is_unique,i.is_primary_key,i.is_unique_constraint,u.user_seeks,u.user_scans,u.user_lookups,u.user_updates FROM sys.indexes i JOIN sys.tables t ON t.object_id=i.object_id LEFT JOIN sys.dm_db_index_usage_stats u ON u.database_id=DB_ID() AND u.object_id=i.object_id AND u.index_id=i.index_id WHERE i.index_id>0 ORDER BY i.is_disabled DESC,u.user_updates DESC; SELECT TOP (50) d.statement,d.equality_columns,d.inequality_columns,d.included_columns,s.user_seeks,s.avg_user_impact FROM sys.dm_db_missing_index_details d JOIN sys.dm_db_missing_index_groups g ON g.index_handle=d.index_handle JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle=g.index_group_handle WHERE d.database_id=DB_ID() ORDER BY s.user_seeks*s.avg_user_impact DESC;';
EXEC sys.sp_executesql @sql;
-- Usage resets; missing-index suggestions are not prescriptions. Duplicate definitions require key/include/filter comparison; not assessed here.
