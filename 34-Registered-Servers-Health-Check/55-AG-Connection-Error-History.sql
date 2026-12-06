-- Module 34 | 55 | On-demand; run on both replicas. No permanent objects.
SET NOCOUNT ON;
DECLARE @Days int = 7, @MaxArchives int = 2; -- Current + up to two archives; increase only if needed.
DECLARE @Since datetime = DATEADD(day,-@Days,GETDATE()), @Archive int;
CREATE TABLE #Archives (ArchiveNo int, LogDate datetime, SizeBytes bigint);
CREATE TABLE #Log (LogDate datetime, ProcessInfo nvarchar(100), [Text] nvarchar(max));
CREATE TABLE #Errors (ArchiveNo int, ErrorMessage nvarchar(4000));
INSERT #Archives EXEC master.dbo.sp_enumerrorlogs 1;
DECLARE logs CURSOR LOCAL FAST_FORWARD FOR SELECT ArchiveNo FROM #Archives WHERE ArchiveNo BETWEEN 0 AND @MaxArchives AND SizeBytes <= 268435456 ORDER BY ArchiveNo;
OPEN logs; FETCH NEXT FROM logs INTO @Archive;
WHILE @@FETCH_STATUS = 0
BEGIN
  BEGIN TRY
    INSERT #Log EXEC master.dbo.xp_readerrorlog @Archive,1,NULL,NULL,@Since,NULL,N'asc';
  END TRY BEGIN CATCH
    INSERT #Errors VALUES(@Archive,ERROR_MESSAGE());
  END CATCH;
  FETCH NEXT FROM logs INTO @Archive;
END;
CLOSE logs; DEALLOCATE logs;
SELECT @@SERVERNAME AS ServerName, LogDate, ProcessInfo, [Text]
FROM #Log WHERE [Text] LIKE N'%10060%' OR [Text] LIKE N'%10054%' OR [Text] LIKE N'%35201%' OR [Text] LIKE N'%35206%' OR [Text] LIKE N'%35250%' OR [Text] LIKE N'%handshake%' OR [Text] LIKE N'%availability replica%' OR [Text] LIKE N'%database mirroring transport%'
ORDER BY LogDate;
SELECT @@SERVERNAME AS ServerName, *, CASE WHEN ArchiveNo > @MaxArchives THEN 'Outside selected range' WHEN SizeBytes > 268435456 THEN 'Skipped: exceeds 256 MB' ELSE 'Selected' END AS ScanStatus FROM #Archives;
SELECT * FROM #Errors;
DROP TABLE #Errors; DROP TABLE #Log; DROP TABLE #Archives;
