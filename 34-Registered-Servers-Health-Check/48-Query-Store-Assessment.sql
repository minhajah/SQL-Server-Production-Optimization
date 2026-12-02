/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 48-Query-Store-Assessment.sql
Purpose : Query Store Assessment
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - validation pending
Frequency: Daily / on demand
============================================================
*/

USE master;
GO
SET NOCOUNT ON;
------------------------------------------------------------
-- SECTION 1: Query Store Assessment
------------------------------------------------------------
DECLARE @RS48 TABLE (Status varchar(12), Item nvarchar(512), Finding nvarchar(4000));
DECLARE @RS48Db sysname, @RS48Sql nvarchar(max);
DECLARE RS48Cursor CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases WHERE database_id>4 AND state=0 AND source_database_id IS NULL AND is_read_only=0 AND ISNULL(sys.fn_hadr_is_primary_replica(name),1)=1;
OPEN RS48Cursor;
FETCH NEXT FROM RS48Cursor INTO @RS48Db;
WHILE @@FETCH_STATUS=0
BEGIN
 BEGIN TRY
  SET @RS48Sql=N'USE '+QUOTENAME(@RS48Db)+N'; SELECT CASE WHEN actual_state_desc=''ERROR'' THEN ''WARNING'' WHEN desired_state_desc=''READ_WRITE'' AND actual_state_desc<>''READ_WRITE'' THEN ''REVIEW'' WHEN max_storage_size_mb>0 AND current_storage_size_mb*100.0/max_storage_size_mb>=90 THEN ''REVIEW'' ELSE ''INFO'' END, DB_NAME(), CONCAT(''Desired='',desired_state_desc,''; actual='',actual_state_desc,''; readonly reason='',readonly_reason,''; used MB='',current_storage_size_mb,''; max MB='',max_storage_size_mb,''; verify policy'') FROM sys.database_query_store_options;';
  INSERT @RS48 EXEC sys.sp_executesql @RS48Sql;
 END TRY
 BEGIN CATCH
  INSERT @RS48 VALUES ('ERROR',@RS48Db,ERROR_MESSAGE());
 END CATCH;
 FETCH NEXT FROM RS48Cursor INTO @RS48Db;
END;
CLOSE RS48Cursor; DEALLOCATE RS48Cursor;
IF NOT EXISTS(SELECT 1 FROM @RS48) INSERT @RS48 VALUES ('REVIEW','Coverage','No eligible accessible primary/standalone user databases returned');
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,SYSUTCDATETIME() AS Capture_Time_UTC, 48 AS Check_ID, q.* FROM (
SELECT Status,Item,Finding FROM @RS48
) q;
