-- Module 34 | 72 | Run on each replica separately; compare by exact login name and SID.
USE master;
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
BEGIN TRY
 IF ISNULL(IS_SRVROLEMEMBER('sysadmin'),0)<>1
 SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,72 Check_ID,'REVIEW' Status,CAST(NULL AS sysname) Login_Name,CAST(NULL AS varchar(172)) Login_SID,CAST(NULL AS bit) Is_Disabled,N'Full login visibility not established' Finding;
 ELSE
 SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,72 Check_ID,'INFO' Status,name Login_Name,CONVERT(varchar(172),sid,1) Login_SID,is_disabled Is_Disabled,N'Local SQL login inventory; compare required application logins across replicas' Finding
 FROM sys.server_principals WHERE type='S' AND sid<>0x01 ORDER BY name;
END TRY
BEGIN CATCH
 SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,72 Check_ID,'ERROR' Status,CAST(NULL AS sysname) Login_Name,CAST(NULL AS varchar(172)) Login_SID,CAST(NULL AS bit) Is_Disabled,ERROR_MESSAGE() Finding;
END CATCH;
-- No password hashes collected. No remote calls. Close dedicated window after use.
