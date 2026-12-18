# Daily GitHub push plan (what you commit on camera each day)

| Day | Commit message | Files |
|---|---|---|
| 0 (teaser) | `chore: repo skeleton + README` | README.md, LICENSE, .gitignore, docs/00_series_plan.md |
| 1 | `day1: lab setup, schema, seed, first queries` | setup/, sql/01-03, sql/tools/, sql/labs/day1_*, docs/03 |
| 2 | `day2: data model labs + GUI trace + homework` | sql/labs/day2_*, sql/xevents/ |
| 3 | `day3: JVS ArgtExplorer + UnconfirmedDealsReport` | endur/plugins/src/.../jvs/, docs/04 |
| 4 | `day4: OpenComponents port + logging + rules-core skeleton` | endur/plugins/src/.../oc/*.java, endur/rules-core/pom.xml |
| 5 | `day5: CR-1042 FRD, TDD, tests, plugin, SQL` | requirement/01-04, endur/rules-core/src, endur/plugins/.../cr1042/, sql/04, sql/labs/day5_* |
| 6 | `day6: performance lab + Allegro corner` | sql/labs/day6_*, allegro/ |
| 7 | `day7: release runbook, deployment checks, CI` | requirement/05, sql/labs/day7_*, .github/workflows/ci.yml, docs/01,02,05 |
| 7 | `day7: report service on AKS, Bicep, CD pipeline` | services/, deploy/, .github/workflows/cd.yml + deploy-aks.yml, docs/06, docs/07 |

Tag at the end: `git tag cr1042-v1.0.0 && git push --tags`
