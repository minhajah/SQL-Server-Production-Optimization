# Validation checklist

Completed: six SQL files inspected for balanced parentheses and absence of common write/DDL/EXEC keywords outside strings/comments; seven numbered scripts present. This is not a SQL syntax parser or runtime test.

Before production rollout:

- [ ] Execute each SQL script on a noncritical standalone instance with authorized DBA access. Confirm one result set and capture identity.
- [ ] Repeat on AG primary and secondary and FCI where applicable. Verify role/dependency evidence.
- [ ] Compare 82 with known active, newly restarted and idle databases; missing counters must not establish inactivity.
- [ ] Compare 83 with known application connections and a successful zero-row capture.
- [ ] Compare 84 against SQL Agent history, manual jobs and purged history.
- [ ] Run 85 locally and against approved running, stopped, named-instance, no-engine and inaccessible hosts. Verify errors are not classified as absence.
- [ ] Validate 86 against known linked server, replication and HA dependencies.
- [ ] Compare 87 with infrastructure inventory; no automatic licensing determination.
- [ ] Record elapsed time, permissions and failures; review impact before broad Registered Servers execution.
- [ ] Reconcile actual target coverage and confirm business ownership before candidate classification.
