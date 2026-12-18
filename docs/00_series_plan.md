# ETRM CODE LAB · 7 days · Endur OpenComponents, JVS & SQL Server (+ Allegro)

**Promise to the viewer:** in 7 videos you go from "I have never opened Endur code" to "I can take a customer
requirement to production" — with a GitHub repo that proves it.

**One running story:** Godavari Energy Trading's Middle Office emails ETRM support (CR-1042). Every day
moves that ticket one step closer to production. Every day ends with a GitHub push.

| Day | Title (video) | Core skills | Hands-on (repo) | Role ladder |
|---|---|---|---|---|
| 1 | **Where Endur code actually runs** | Endur runtime map, script types, AVS→JVS→OC, where docs live and how to search them, lab setup | `setup/`, `sql/01-04`, `day1_first_queries.sql` | Tester: read the book in SQL |
| 2 | **The 12 tables behind every Endur screen** | ab_tran grain & versions, tran info, party BU/LE, events, prices, confirms, query_result; T-SQL windows, APPLY, PIVOT; trace the GUI with Extended Events | `day2_data_model.sql`, `day2_exercises.sql`, `xevents/` | Tester → Support/Dev |
| 3 | **JVS from zero** | IScript, argt/returnt, Table API (1-based), execISql, Query/query_result, memory (destroy), OException, logging, code review checklist | `jvs/ArgtExplorer`, `jvs/UnconfirmedDealsReport` | Developer |
| 4 | **OpenComponents: modern Endur** | Plugin model & @ScriptCategory, Context/Session, factories, Table/ConstTable (0-based), Transaction & fields, dispose, Eclipse/Maven setup, JVS→OC migration map | `oc/UnconfirmedDealsReportOC`, `Log`, `rules-core` | Developer |
| 5 | **Requirement → code, live (CR-1042)** | BA: email→FRD→Gherkin; Architect: option analysis; Dev: Ops Service pre-process plugin, DAO, audit, config; Tester: 17 test cases | `requirement/01-04`, `oc/cr1042/*`, `day5_cr1042.sql`, unit tests | BA + Dev + Tester |
| 6 | **40 s → 0.4 s + the Allegro way** | Execution plans, SARGability, implicit conversion, covering indexes, parameter sniffing, N+1 in Endur code, NOLOCK myths, Query Store; Allegro: C# class events, Visual/Data Model, SSRS | `day6_performance.sql`, `allegro/` | Senior Dev |
| 7 | **Ship it + your career map** | DEV→TEST→UAT→PROD, Git branching, CI, migration packages (e.g. CMM), **Azure landing zone, Kubernetes basics, CI/CD to AKS, CronJob, rolling/blue-green/canary/rollback**, runbook, kill switch, hypercare, incident triage; career ladder, certifications, 30-min architect prep | `day7_deployment_checks.sql`, `requirement/05`, `services/`, `deploy/`, `cd.yml`, `docs/06-07` | Solution Architect |

## Format of every episode (~25–32 min)
1. **Cold open (0:00–0:30):** a production moment (a deal that should not have gone through, a 40-second query, a 3 AM failure). No "hi, welcome".
2. **Promise (0:30–1:00):** what you will be able to do by the end + what gets pushed to GitHub today.
3. **Concept blocks** with animated slides (each 3–5 min), each closed by a **"Do it now"** demo in SSMS / Eclipse / Endur.
4. **Interview corner** (3 questions, answers on screen).
5. **Homework + GitHub push + tomorrow's cliffhanger.**

## What viewers can do WITHOUT an Endur licence
- Everything in SQL (Days 1, 2, 5, 6, 7) on the lab database.
- Build and unit-test the CR-1042 rules (`endur/rules-core`) — CI runs them on every push.
- Read and review all Endur plugin code; compile it only with their employer's licensed jars.

## Ground rules said on camera (protect yourself and your viewers)
- The lab schema is **modelled on** Endur table names; it is not the vendor schema.
- Vendor documentation, jars and client data never go to GitHub.
- API names are shown for learning; the Javadoc of *your* installation is the final authority.
