-- Module 34 | Group G | Run in a selected user database, one at a time.
-- Integer identity types only; metadata, not row counts or growth forecast.
SET NOCOUNT ON;
SET LOCK_TIMEOUT 5000;
SET DEADLOCK_PRIORITY LOW;
BEGIN TRY
;WITH I AS (
 SELECT s.name AS SchemaName,t.name AS TableName,c.name AS ColumnName,c.system_type_id,
 TRY_CONVERT(decimal(38,0),c.last_value) AS LastValue,
 TRY_CONVERT(decimal(38,0),c.increment_value) AS IncrementValue
 FROM sys.identity_columns c JOIN sys.tables t ON t.object_id=c.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id
 WHERE t.is_ms_shipped=0 AND c.system_type_id IN (48,52,56,127)
), B AS (
 SELECT *,CASE system_type_id WHEN 48 THEN CONVERT(decimal(38,0),255) WHEN 52 THEN 32767 WHEN 56 THEN 2147483647 ELSE CONVERT(decimal(38,0),'9223372036854775807') END AS UpperBound,
 CASE system_type_id WHEN 48 THEN CONVERT(decimal(38,0),0) WHEN 52 THEN -32768 WHEN 56 THEN -2147483648 ELSE CONVERT(decimal(38,0),'-9223372036854775808') END AS LowerBound FROM I
), R AS (
 SELECT *,CASE WHEN IncrementValue>0 THEN UpperBound-LastValue WHEN IncrementValue<0 THEN LastValue-LowerBound END AS RemainingUnits FROM B
)
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS Server_Name,DB_NAME() AS Database_Name,73 AS Check_ID,
 CASE WHEN RemainingUnits IS NULL OR IncrementValue IS NULL OR IncrementValue=0 THEN 'REVIEW' WHEN RemainingUnits<ABS(IncrementValue) THEN 'CRITICAL' WHEN RemainingUnits<=ABS(IncrementValue)*1000 THEN 'WARNING' ELSE 'INFO' END AS Status,
 SchemaName,TableName,ColumnName,LastValue,IncrementValue,LowerBound,UpperBound,RemainingUnits
FROM R ORDER BY RemainingUnits;
SELECT 'Coverage' AS Item,'Integer identities only; empty results not proof of absence; verify metadata visibility; decimal identities and sequences excluded; 1000 increments provisional; reseeding/cache may change estimates' AS Finding;
END TRY
BEGIN CATCH
 SELECT 73 AS Check_ID,'ERROR' AS Status,ERROR_NUMBER() AS Error_Number,ERROR_LINE() AS Error_Line,ERROR_MESSAGE() AS Finding;
END CATCH;
