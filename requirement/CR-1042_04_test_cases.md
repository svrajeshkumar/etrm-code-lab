# CR-1042 · Test cases (Tester)

Environment: TEST. Business date 2026-12-11. Data: `04_user_tables_cr1042.sql` limits.
Automated unit coverage: `endur/rules-core` → `Cr1042RulesTest` (TC-01..TC-10 logic).
Below = the **system** tests run in Endur by a tester. Evidence = screenshot + audit row + SQL output.

| TC | Type | Pre-condition | Steps | Expected | Evidence query |
|---|---|---|---|---|---|
| TC-01 | Scope | ComFut deal, no broker | Validate | Validated, no CR-1042 message; audit SCOPE=PASS | `SELECT * FROM USER_cr1042_audit WHERE deal_tracking_num=@d` |
| TC-02 | Negative | OTC swap, Broker empty, cpty Northwind | Validate | Blocked: "Broker is mandatory" | audit BROKER_REQUIRED=BLOCK |
| TC-03 | Negative | Broker = "   " (spaces) | Validate | Blocked as TC-02 | same |
| TC-04a | Negative | Cpty Suncoast (limit expired 2026-11-30) | Validate | Blocked: "No active credit limit" | audit NO_LIMIT=BLOCK |
| TC-04b | Negative | Cpty Prairie Wind (no limit row) | Validate | Blocked: "No active credit limit" | audit NO_LIMIT=BLOCK |
| TC-05 | Negative | Krishna River, notional 995,994 | Validate | Blocked: "Credit limit breach" | audit CREDIT_LIMIT=BLOCK, exposure 34,462,438 |
| TC-06 | Boundary | Krishna River, notional exactly limit − exposure | Validate | Validated, audit WARN | audit CREDIT_LIMIT=WARN |
| TC-07 | Negative | TC-05 as a SELL | Validate | Blocked (absolute notional) | audit BLOCK |
| TC-08 | Positive | Northwind, 500,000, broker Amerex | Validate | Validated, audit PASS | audit PASS |
| TC-09 | Negative | Broker empty AND breach | Validate | ONE message listing both reasons | audit 2 BLOCK rows |
| TC-11 | Amendment | Validated Krishna deal, amend volume −10%, re-validate | Re-validate | Passes; own old version NOT double counted | exposure_usd in audit excludes old version |
| TC-12 | Kill switch | `ENABLED`=N | Repeat TC-05 | Validated; log "KILL SWITCH OFF - would have blocked" | log + audit BLOCK row still written |
| TC-13 | Error path | Rename `USER_cr1042_credit_limit` in TEST | Validate any OTC deal | Blocked with "could not run its checks" | log ERROR with stack |
| TC-14 | Bulk path | Upload 50 deals via your deal upload/interface | Validate | Same rules applied to every deal | audit row count = 50 × checks |
| TC-15 | Report | 06:45 task run (or manual) | Open CSV | Rows match `EXEC usp_cr1042_daily_exceptions` exactly | row-by-row compare |
| TC-16 | Performance | 200 validations in TEST | Measure | p95 added time ≤ 300 ms | log timings |
| TC-17 | Regression | Existing Ops Services on Validated | Validate standard deals | Unchanged behaviour | regression pack |

**Tester tip:** for every negative case, also prove the *positive twin* (fix the data, re-validate, it passes).
That is what separates a test case from a screenshot.
