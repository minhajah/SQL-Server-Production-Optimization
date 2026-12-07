## SQL Server Utilization & Lifecycle Management (81–87)

Read-only evidence collection to identify active workloads, low utilization, potential inactive instances and infrastructure dependencies. Run separately from the daily consolidated export.

| Script | Description | Frequency |
|---|---|---|
| 81 | SQL Instance Utilization Assessment | Weekly |
| 82 | Database Inactivity Assessment | Daily/weekly |
| 83 | Application Connection Inventory | Daily |
| 84 | SQL Agent Business Job Utilization | Weekly |
| 85 | SQL Installation Discovery (PowerShell) | Monthly |
| 86 | SQL Instance Decommissioning Readiness | On demand |
| 87 | SQL License and Resource Utilization | Monthly |

See [Utilization & Lifecycle guide](README-Utilization-Lifecycle.md) for collection workflow, interpretation, limitations and validation. No single snapshot proves an instance is unused. Never automatically shut down or decommission an instance. Script 55 is unchanged.
