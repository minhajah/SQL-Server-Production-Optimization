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

## Revision 4

- [ ] Verify OS and SQL uptime against Windows boot time and SQL startup time on UAT.
- [ ] Test boundaries 35, 45 and 90 days by adjusting thresholds in a test copy or evaluating synthetic tick values; restore defaults afterwards.
- [ ] Verify Check ID 27 appears in script 24, is flagged in 25 when WARNING/CRITICAL/REVIEW/ERROR, and summary 26 returns 14 categories with unchanged columns.
- [ ] Verify INFO is visible in 24/27 but not treated as an exception.
- [ ] Verify CDC and NULL warning fixes remain effective; check actual monitoring account permissions.
- [ ] Verify actual pending reboot separately with Infrastructure; never restart based on uptime alone.
- [ ] Confirm quorum, witness and AG readiness before approved rolling maintenance.

## Always On endpoint diagnostics (Script 28)

- [ ] Compile and run on SQL Server 2019/2022 standalone and AG UAT using monitoring credentials; verify endpoint and DMV visibility.
- [ ] Compare replica URL, actual local listening port and last error timestamp with SSMS dashboard.
- [ ] Verify secondary-only runtime state is not interpreted as a remote failure.
- [ ] Test both directions from replica Windows hosts using configured destination ports; document results.
- [ ] Confirm explicit endpoint permissions and transport rows are not treated as proof of effective authentication or bidirectional connectivity.
- [ ] Verify 04 and 26 after an approved resolution; confirm synchronization and queues.

## Advanced diagnostics (29–38)

- [ ] Compile and execute each script on SQL Server 2019 and 2022 UAT, with the actual monitoring account.
- [ ] Verify standalone and AG behavior, missing rows and permission errors.
- [ ] Confirm no permanent objects or configuration changes; measure query overhead.
- [ ] 29: Before rolling maintenance: quorum, votes and witness; confirm with Infra/WSFC.
- [ ] 30: Repeat queue samples; investigate suspended databases and recovery errors.
- [ ] 31: Repeat scheduler samples; correlate CPU with expensive requests and host metrics.
- [ ] 32: Verify sustained grants, OS pressure and memory configuration.
- [ ] 33: Compare interval latency, volume headroom and storage metrics.
- [ ] 34: Check tempdb space, file configuration and allocation waits.
- [ ] 35: Identify truncation holdup, growth limits and active transactions.
- [ ] 36: Trace blocker relationships and sleeping open transactions.
- [ ] 37: Identify expensive statements; inspect one selected cached plan if necessary.
- [ ] 38: Check local backup evidence and failed jobs; confirm PPDM catalog and restore readiness.
- [ ] Verify 33 under idle and busy workload; check reset/missing samples.
- [ ] Verify 37 with a NULL plan handle and one selected handle; sanitize sensitive query text.
- [ ] Verify Windows patch and quorum evidence independently with Infra.
- [ ] Confirm all 14 daily categories remain unchanged; no daily SQL scripts replaced.

## Check ID 39 validation (pending)

- [ ] No maintenance jobs: category REVIEW, not empty output.
- [ ] Disabled or unscheduled candidate job: REVIEW.
- [ ] Recent successful candidate: INFO (not confirmed coverage).
- [ ] Missing or stale CHECKDB property: REVIEW.
- [ ] External maintenance/AG offload: verify manually.
- [ ] Restricted monitoring login: REVIEW or ERROR, never assumed healthy.
- [ ] Scripts 24–26 return 15 distinct categories with unchanged output schema.
- [ ] Confirm no maintenance commands execute and compare runtime overhead in UAT.

## Release extension validation (pending)

- [ ] Scripts 27 and 28 restored; verify endpoint and uptime results.
- [ ] Confirm all 22 distinct daily Check IDs in 24–26, including 40, 41, 42, 48, 53.
- [ ] Validate metadata permissions, error log enumeration, Query Store off/read-only/error and inaccessible databases.
- [ ] Verify suspect page history, file growth restrictions and long-running Agent jobs without changing production configuration.
- [ ] Test each new diagnostic in UAT; use approved database parameters in 46/47.
- [ ] Test CDC-disabled and NULL aggregate cases again.
- [ ] Test multi-server merged output and missing instance coverage.


## AG revision validation (pending runtime)
- [ ] Standalone, sync healthy, async healthy, resolving and suspended replicas.
- [ ] Disconnected replica with and without visible database states; compare both nodes.
- [ ] Zero/NULL send and redo rates; no divide-by-zero.
- [ ] Script 55 retains 105 SQL output columns, 22 categories; verify actual CSV header order.
- [ ] No AG findings suppressed; Excel grouping is investigative, not proof of common cause.
- [ ] Validate on UAT and an approved production pilot.

## Security / worker extension

- [ ] UAT: 67 encrypted, unencrypted, transitional and inaccessible databases; compare approved policy and replica coverage.
- [ ] UAT: 68 mapped, orphaned, contained, unavailable DB and restricted metadata cases.
- [ ] UAT: 69 certificate, non-certificate protector, expiry, missing export evidence and replica access.
- [ ] UAT: 70 normal and observed worker pressure; no artificial production workload.
- [ ] Compare headers with prior 55; verify 22 distinct categories and Excel mappings/formulas in Office 2016.
- [ ] Verify permissions, overhead and no persistent objects before production use.
