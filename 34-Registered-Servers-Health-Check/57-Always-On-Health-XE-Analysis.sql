-- Module 34 | 57 | On-demand. Reads current AlwaysOn_health XEL only by default.
SET NOCOUNT ON;
DECLARE @Hours int=168, @File nvarchar(4000), @Pattern nvarchar(4000)=NULL; -- Optional explicit rollover wildcard; review file sizes first.
SELECT @File=x.TargetXml.value('(EventFileTarget/File/@name)[1]','nvarchar(4000)') FROM sys.dm_xe_sessions s JOIN sys.dm_xe_session_targets t ON s.address=t.event_session_address CROSS APPLY (SELECT TRY_CONVERT(xml,t.target_data) AS TargetXml) x WHERE s.name=N'AlwaysOn_health' AND t.target_name=N'event_file';
SELECT @@SERVERNAME AS ServerName,@File AS CurrentFile,@Pattern AS OverridePattern;
IF COALESCE(@Pattern,@File) IS NULL BEGIN SELECT 'No active event_file target. Review XE session configuration; no changes made.' AS Status; RETURN; END;
DECLARE @Since datetime2=DATEADD(hour,-@Hours,SYSUTCDATETIME());
BEGIN TRY
 SELECT TOP (2000) @@SERVERNAME AS ServerName, f.timestamp_utc AS EventUTC,f.object_name AS EventName,TRY_CONVERT(xml,f.event_data) AS EventXml,f.file_name,f.file_offset FROM sys.fn_xe_file_target_read_file(COALESCE(@Pattern,@File),NULL,NULL,NULL) f WHERE f.timestamp_utc>=@Since ORDER BY f.timestamp_utc DESC;
END TRY BEGIN CATCH SELECT ERROR_NUMBER() AS ErrorNumber,ERROR_MESSAGE() AS ErrorMessage; END CATCH;
