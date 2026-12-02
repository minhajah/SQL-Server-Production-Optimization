/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 45-Database-Configuration-Assessment.sql
Purpose : Database Configuration Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: On demand (single affected instance)
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Database Configuration Assessment
------------------------------------------------------------
SELECT name,compatibility_level,recovery_model_desc,is_auto_close_on,is_auto_shrink_on,page_verify_option_desc,is_auto_create_stats_on,is_auto_update_stats_on,is_auto_update_stats_async_on,is_trustworthy_on,is_db_chaining_on,
 CASE WHEN is_auto_close_on=1 OR is_auto_shrink_on=1 OR page_verify_option_desc<>'CHECKSUM' OR is_auto_update_stats_on=0 THEN 'REVIEW' ELSE 'INFO' END AS Status
FROM sys.databases WHERE database_id>4 AND source_database_id IS NULL;
