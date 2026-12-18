# ETRM CODE LAB — 7 days of Endur OpenComponents, JVS & SQL Server (+ Allegro)

> A real customer request (**CR-1042**) taken from a Middle Office email to production code,
> one day at a time, with the YouTube series of the same name.

[![CI](https://img.shields.io/badge/CI-rules%20%2B%20SQL-blue)](.github/workflows/ci.yml)

## Start here
1. `setup/README_setup.md` — SQL Server lab in 15 minutes (Docker or Developer edition).
2. `docs/00_series_plan.md` — what each day covers.
3. Run `sql/labs/day1_first_queries.sql`.

## Map
| Folder | What |
|---|---|
| `sql/` | Educational ETRM schema (modelled on Endur table names), seed generator, daily labs, GUI-trace script |
| `endur/rules-core` | CR-1042 business rules in plain Java + JUnit tests — **runs without Endur** |
| `endur/plugins` | JVS and OpenComponents plugins — compile with your employer's licensed Endur jars |
| `allegro/` | The same requirement the Allegro (C#/.NET) way — illustrative |
| `services/cr1042-report-api` | The 07:00 report as a containerised service (FastAPI + CronJob job), with tests |
| `deploy/` | Kubernetes manifests (kustomize base + dev/uat/prod), Azure Bicep (AKS, ACR, Key Vault, Monitor, workload identity) |
| `requirement/` | Business email → FRD → TDD → test cases → release runbook |
| `docs/` | Roadmap per role, certification map, documentation navigation, JVS↔OC cheat sheet, 35 interview Qs, Azure/AKS guide, 30-min Solution Architect prep sheet |
| `daily-log/` | What gets pushed each day |

## Honest limits
- The schema is **not** the vendor schema; IDs and columns differ in real installations.
- Endur/Allegro API names are shown for learning — your installation's Javadoc/SDK is the authority.
- No vendor binaries, documentation or client data belong in this repo. Please keep forks clean too.

## Do the homework, then show it
Fork → add `sql/labs/my_answers/` → push → link the repo in your CV. That repo is your interview.
