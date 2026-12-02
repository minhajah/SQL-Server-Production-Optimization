# Module 34 – Validation Checklist

- [ ] SQL Server 2019 standalone UAT: all scripts compile and run.
- [ ] SQL Server 2022 standalone UAT: verify DMV and error-log permissions.
- [ ] Always On UAT: primary, synchronous secondary and asynchronous DR.
- [ ] Verify unavailable server detection using SSMS connection count.
- [ ] Validate backup thresholds against PPDM and replica history.
- [ ] Verify job visibility, CPU sample age, memory pressure and no-blocking results.
- [ ] Verify deadlock retention and error-log skip on oversized files.
- [ ] Measure elapsed time, CPU, I/O and concurrent multi-server overhead.
- [ ] Confirm summary and exception results agree for a stable test workload.
- [ ] Production pilot approval before broad rollout.

## Revision 2

- [ ] Compile/run each script on SQL Server 2019 and 2022 using actual monitoring credentials.
- [ ] Check merged results, unreachable hosts, empty rows and native errors.
- [ ] Run 07 on standalone and AG replicas; validate log usage.
- [ ] Run 15 individually; verify oversized log is skipped without reading it.
- [ ] Verify 24–26 agree for stable workload and report all 13 check IDs.
- [ ] Check CPU, duration, logical reads and tempdb impact on UAT and one approved production pilot.
- [ ] Confirm PPDM backup SLA and AG replica coverage.

## Revision 3

- [ ] Validate 07 with nearly full logs, disabled growth and LOG_BACKUP.
- [ ] Confirm local backup policy, missing history, AG and PPDM cases.
- [ ] Confirm CDC job match, unrecognized WAITFOR, blockers and open transactions.
- [ ] Compare 18 interval and cumulative metrics under active and idle workloads.
- [ ] Re-run 24-26 on UAT and verify 13 check IDs and unchanged result schemas.
- [ ] Validate 30-second sampling and permission/overhead on one approved production pilot.
