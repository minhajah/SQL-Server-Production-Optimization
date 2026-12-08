/*
============================================================
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 07-Transaction-Log-Utilization.sql
Purpose : Transaction Log Utilization
Type    : Read-Only Monitoring Assessment
Impact  : Low - validation pending
Frequency: Daily (Proposed)
============================================================
*/

USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- SECTION 1: Transaction Log Utilization
------------------------------------------------------------

DECLARE @RS34Log TABLE (DatabaseName nvarchar(128), LogSizeMB float, UsedPct float, LogStatus int);
INSERT @RS34Log EXEC ('DBCC SQLPERF(LOGSPACE) WITH NO_INFOMSGS');
;WITH L AS (
    SELECT l.*, d.log_reuse_wait_desc,
        g.GrowableFiles, g.MinVolumeFreeMB,
        CASE WHEN l.UsedPct IS NULL OR l.UsedPct<0 OR l.UsedPct>100 OR l.LogSizeMB IS NULL OR l.LogSizeMB<=0 OR d.database_id IS NULL THEN 'REVIEW'
             WHEN l.UsedPct >= 95 AND (d.log_reuse_wait_desc IS NULL OR d.log_reuse_wait_desc <> 'NOTHING' OR ISNULL(g.GrowableFiles,0)=0) THEN 'CRITICAL'
             WHEN l.UsedPct >= 90 THEN 'WARNING' ELSE 'INFO' END AS Status
    FROM @RS34Log l LEFT JOIN sys.databases d ON d.name=l.DatabaseName
    OUTER APPLY (
        SELECT SUM(CASE WHEN f.growth>0 AND (CASE WHEN f.max_size=-1 THEN 268435456 ELSE f.max_size END)>f.size
                         AND v.available_bytes >= x.NextGrowthBytes
                         AND (CONVERT(bigint,CASE WHEN f.max_size=-1 THEN 268435456 ELSE f.max_size END)-f.size)*8192 >= x.NextGrowthBytes
                        THEN 1 ELSE 0 END) AS GrowableFiles,
               (SELECT MIN(v2.available_bytes/1048576.0)
                FROM sys.master_files f2
                CROSS APPLY sys.dm_os_volume_stats(f2.database_id,f2.file_id) v2
                WHERE f2.database_id=d.database_id AND f2.type=1 AND f2.state=0
                  AND v2.available_bytes IS NOT NULL) AS MinVolumeFreeMB
        FROM sys.master_files f
        OUTER APPLY sys.dm_os_volume_stats(f.database_id,f.file_id) v
        CROSS APPLY (SELECT CASE WHEN f.is_percent_growth=1 THEN CEILING(CONVERT(decimal(28,4),f.size)*f.growth/100.0/8)*65536 ELSE CONVERT(bigint,f.growth)*8192 END AS NextGrowthBytes) x
        WHERE f.database_id=d.database_id AND f.type=1 AND f.state=0
    ) g
)
SELECT CAST(SERVERPROPERTY('ServerName') AS nvarchar(128)) AS Server_Name, SYSUTCDATETIME() AS Capture_Time_UTC, DatabaseName AS Database_Name, LogSizeMB, UsedPct, CAST(LogSizeMB*(100-UsedPct)/100 AS decimal(19,2)) AS FreeLogMB, log_reuse_wait_desc, GrowableFiles, MinVolumeFreeMB, Status FROM L ORDER BY UsedPct DESC;
