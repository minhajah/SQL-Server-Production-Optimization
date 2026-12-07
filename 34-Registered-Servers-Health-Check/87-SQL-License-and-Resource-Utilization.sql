/*
Project : SQL Server Production Optimization
Module  : 34 - Registered Servers Health Check
Script  : 87-SQL-License-and-Resource-Utilization.sql
Type    : Read-Only Monitoring Assessment
Impact  : Low expected; runtime validation pending
Frequency: Monthly
*/
USE master;
GO
SET NOCOUNT ON;
DECLARE @CaptureUTC datetime2(7) = SYSUTCDATETIME();
-- Resource inventory, not a license entitlement or savings calculator.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) Server_Name,@CaptureUTC Capture_Time_UTC,
 SERVERPROPERTY('Edition') SQL_Edition,SERVERPROPERTY('ProductVersion') SQL_Version,
 i.cpu_count Logical_CPU_Visible,i.scheduler_count Scheduler_Count,i.hyperthread_ratio,
 CONVERT(decimal(19,2),i.physical_memory_kb/1048576.0) OS_Memory_GB,
 CONVERT(decimal(19,2),m.physical_memory_in_use_kb/1024.0) SQL_Process_Memory_MB,
 (SELECT CONVERT(bigint,value_in_use) FROM sys.configurations WHERE name='max server memory (MB)') Max_SQL_Memory_MB,
 (SELECT CONVERT(decimal(19,2),SUM(CONVERT(bigint,size))/128.0) FROM sys.master_files) Allocated_SQL_File_MB,
 i.sqlserver_start_time SQL_Start_Time_Local,
 'VERIFY_HOST_VM_HISTORY_AND_LICENSE_ENTITLEMENT' Assessment
FROM sys.dm_os_sys_info i CROSS JOIN sys.dm_os_process_memory m;
