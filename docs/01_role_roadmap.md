# Tester → Developer → BA → Solution Architect: what to take from each day

| Skill | Tester | Developer | BA | Solution Architect |
|---|---|---|---|---|
| SQL on the ETRM DB | Evidence queries, data setup, reconcile report vs SQL (Days 1-2, 5) | Everything in Days 2, 5, 6 | Validate requirements against real data, size the problem | Data ownership, indexing strategy, reporting separation |
| Endur runtime | Where to see logs, which service ran | All script types, plugin lifecycle | Which hook point a requirement implies | Option analysis (Ops Service vs field script vs batch) |
| JVS / OC | Read code to write better tests | Write, debug, review | Read enough to estimate | Code standards, rules-vs-glue separation, testability |
| Requirement docs | Test cases from acceptance criteria | TDD sections, estimates | Email → FRD → Gherkin → sign-off | Decisions log, NFRs, risks |
| Deployment | Smoke tests, regression pack | Build, package, migration | Release note, UAT plan | Environment strategy, CI/CD, rollback, kill switches |
| Interview proof | Repo: `CR-1042_04_test_cases.md` adapted to your own CR | Repo: plugins + green CI | Repo: FRD for your own CR | Repo: TDD with options + decisions |

## 90-day plan after the series
| Weeks | Do | Show |
|---|---|---|
| 1-2 | Re-do every lab without looking at solutions | `my_answers/` folder in your fork |
| 3-4 | Write CR-1043 yourself (e.g. "block trades with a portfolio/BU mismatch") end to end | FRD + rules + tests + SQL |
| 5-8 | Certification track (see 02_certification_map.md) | badge on LinkedIn |
| 9-12 | Mock interviews with the interview bank; contribute fixes to this repo | PRs, posts |
