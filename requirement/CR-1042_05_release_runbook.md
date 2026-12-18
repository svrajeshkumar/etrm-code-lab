# CR-1042 · Release note, deployment runbook, rollback (Day 7)

## Release note (what the business reads)
**CR-1042 - Credit & broker controls on validation.** From 2026-12-21, OTC deals are blocked at validation when
(a) Broker is empty, (b) the counterparty has no active credit limit, or (c) the deal would exceed the limit.
Deals at or above the warning level are allowed and listed in the 06:45 report. Futures are unaffected.
Middle Office maintains limits. Questions: ETRM Support.

## Environments path
`DEV (developer) → TEST (tester, TC-01..17) → UAT (business sign-off) → PROD`
Every step uses the **same jar build** and **same scripts**: only configuration values differ.

## Pre-requisites
- [ ] Change ticket approved (CAB), window: Saturday 10:00–12:00, after EOD, no batch running
- [ ] UAT sign-off attached (Anita Rao, Credit Risk)
- [ ] Jar built by CI from tag `cr1042-v1.0.0`, checksum recorded
- [ ] Credit limits signed off by MO (MERGE script reviewed)
- [ ] Rollback rehearsed in UAT

## Steps
| # | Who | Step | Check |
|---|---|---|---|
| 1 | DBA | Run `day7_deployment_checks.sql` section A | right server, objects absent |
| 2 | DBA | Run `04_user_tables_cr1042.sql` | tables + config rows exist |
| 3 | DBA | Run procs from `day5_cr1042.sql`; create index (TDD §5) | `sp_help` shows objects |
| 4 | ETRM dev | Import `cr1042-endur-plugins-1.0.0.jar` and register plugins (or import the migration package exported from UAT, e.g. via CMM) | plugin visible, version 1.0.0 |
| 5 | ETRM dev | Create Ops Service `CR1042_CreditCheck` **with ENABLED=N** | definition active |
| 6 | ETRM dev | Create Task `CR1042_DailyExceptions` + 06:45 schedule + mail step | manual run OK |
| 7 | Tester | Smoke: TC-02, TC-05, TC-08 in PROD with a test counterparty / test portfolio, then cancel deals | audit rows |
| 8 | Lead | Flip `ENABLED=Y` | config row |
| 9 | DBA | Section C post-checks | outputs in ticket |

## Rollback (decision owner: ETRM lead)
| Trigger | Action |
|---|---|
| Traders blocked wrongly at scale | `UPDATE USER_cr1042_config SET config_value='N' WHERE config_key='ENABLED'` (seconds, no release) |
| Plugin errors | Deactivate Ops Service definition; previous behaviour restored |
| Full backout | Remove Ops Service + task, drop procs (section D). **Keep audit + limit tables.** |

## Hypercare (5 business days)
Daily: section E query, review WARN/BLOCK counts with MO, check p95 timings in logs, close with a hypercare report.
