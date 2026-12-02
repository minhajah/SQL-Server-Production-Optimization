/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 40-Database-Corruption-Assessment.sql
Purpose : Database Corruption Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: Daily / on demand
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Database Corruption Assessment
------------------------------------------------------------
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, 40 AS Check_ID, q.* FROM (
SELECT CASE WHEN event_type IN (1,2,3) THEN 'CRITICAL' ELSE 'REVIEW' END AS Status,
 CONCAT(DB_NAME(database_id),' / ',file_id,':',page_id) AS Item,
 CONCAT('Suspect page event=',event_type,'; errors=',error_count,'; last update=',last_update_date,'; verify current state and repair history') AS Finding
FROM msdb.dbo.suspect_pages
UNION ALL SELECT 'INFO','Suspect pages','No retained suspect page rows; not proof of integrity' WHERE NOT EXISTS (SELECT 1 FROM msdb.dbo.suspect_pages)
) q;
