/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 68-Orphaned-Users-Assessment.sql
Type    : Read-Only Monitoring Assessment
Impact  : Controlled - UAT validation pending
Frequency: Weekly / after restore or failover; single instance
============================================================
*/
USE master;
GO
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;

-- SQL-authenticated, instance-mapped users only. Windows/group and contained users are outside scope.
-- Metadata visibility must be verified; explicit DENY may still limit results.
DECLARE @Results TABLE (Database_Name sysname, User_Name sysname NULL, Status varchar(12), Finding nvarchar(4000));
DECLARE @db sysname, @state int, @access int, @snapshot int, @sql nvarchar(max);
IF ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
BEGIN
 INSERT @Results VALUES (N'master',NULL,'REVIEW',N'Full server login visibility not established; use an approved account.');
END
ELSE
BEGIN
 DECLARE dbs CURSOR LOCAL FAST_FORWARD FOR
 SELECT name,state,HAS_DBACCESS(name),source_database_id FROM sys.databases WHERE database_id>4;
 OPEN dbs; FETCH NEXT FROM dbs INTO @db,@state,@access,@snapshot;
 WHILE @@FETCH_STATUS=0
 BEGIN
  IF @state<>0 OR ISNULL(@access,0)<>1 OR @snapshot IS NOT NULL
   INSERT @Results VALUES (@db,NULL,'REVIEW',N'Database offline, inaccessible or snapshot; not assessed.');
  ELSE
  BEGIN TRY
   SET @sql=N'USE '+QUOTENAME(@db)+N';
   IF ISNULL(HAS_PERMS_BY_NAME(DB_NAME(),''DATABASE'',''VIEW DEFINITION''),0)<>1
    SELECT DB_NAME(),CAST(NULL AS sysname),''REVIEW'',N''Insufficient database metadata visibility.'';
   ELSE
   BEGIN
    SELECT DB_NAME(),dp.name,''REVIEW'',CONCAT(N''Instance-authenticated SQL user SID has no matching visible SQL login; user SID='',CONVERT(varchar(172),dp.sid,1),N''; same-name login SID='',COALESCE((SELECT CONVERT(varchar(172),sp2.sid,1) FROM sys.server_principals sp2 WHERE sp2.name COLLATE DATABASE_DEFAULT=dp.name),''NONE''),N''; verify replica policy.'')
    FROM sys.database_principals dp
    WHERE dp.type=''S'' AND dp.authentication_type=1 AND dp.principal_id>4
      AND NOT EXISTS (SELECT 1 FROM sys.server_principals sp WHERE sp.sid=dp.sid AND sp.type=''S'');
    IF @@ROWCOUNT=0 SELECT DB_NAME(),CAST(NULL AS sysname),''INFO'',N''No candidate orphaned SQL users found in visible metadata.'';
   END;';
   INSERT @Results EXEC sys.sp_executesql @sql;
  END TRY
  BEGIN CATCH
   INSERT @Results VALUES (@db,NULL,'ERROR',ERROR_MESSAGE());
  END CATCH;
  FETCH NEXT FROM dbs INTO @db,@state,@access,@snapshot;
 END;
 CLOSE dbs; DEALLOCATE dbs;
END;
IF NOT EXISTS(SELECT 1 FROM @Results) INSERT @Results VALUES(N'master',NULL,'REVIEW',N'No visible user databases; verify coverage.');
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,SYSUTCDATETIME() Capture_Time_UTC,68 Check_ID,* FROM @Results ORDER BY Database_Name,User_Name;

-- Dedicated SSMS session: close window after use.
