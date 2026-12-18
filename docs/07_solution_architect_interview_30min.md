# ETRM Solution Architect · 30-minute interview prep sheet

**How to use it:** read it top to bottom in 30 minutes the evening before, then again the morning of the interview.
Each answer is written to be **said out loud in 30–60 seconds**. Bold = the words the interviewer is listening for.

| Minutes | Block | What you do |
|---|---|---|
| 0–3 | Your opening | Learn the 60-second pitch |
| 3–10 | Rapid fire (20 Qs) | One-line answers, out loud |
| 10–18 | The design question | Practise the 6-step structure on CR-1042 |
| 18–25 | Scenarios (10 Qs) | Incidents, upgrades, migrations, trade-offs |
| 25–28 | Leadership & behaviour (5 Qs) | STAR answers from your own projects |
| 28–30 | Numbers + your questions | Memorise the numbers, pick 3 questions to ask |

---

## 0–3 min · Your 60-second opening (fill in the brackets)
> "I'm an ETRM [developer / lead] with [N] years on [Endur / Allegro / RightAngle], mostly in [gas & power / oil / LNG] trading.
> I've worked across the trade lifecycle: deal capture, valuation and EOD, confirmations, settlements and the integrations around them.
> Recently I [designed / led] [one concrete thing: e.g. a pre-trade credit control on validation, an Azure migration of our reporting services].
> I make sure every design has its **options written down, its NFRs agreed up front, and its rollback planned before go-live**.
> That's what I'd bring here."

---

## 3–10 min · Rapid fire (answer each in one breath)
1. **What does a solution architect own on an ETRM programme?** → The end-to-end design: options and decisions, NFRs, integrations, data ownership, environments and the rollout/rollback plan. Not every line of code.
2. **Configure vs customise?** → **Configure first**; customise only where the business genuinely differentiates. Every custom script is an upgrade cost.
3. **Where do you put a "block on validate" rule in Endur?** → **Ops Service pre-process** on the status transition: it covers GUI, uploads and interfaces, and it can block.
4. **Pre- vs post-process?** → Pre can block and adds latency; post reacts after commit (alerts, documents, downstream messages).
5. **JVS vs OpenComponents in one line?** → Same platform; OC is the plugin model with annotations, factories and 0-based tables. **New work in OC**, read JVS fluently.
6. **How do you make Endur code testable?** → **Rules in plain Java, plugin as thin glue**, unit tests in CI without the vendor jars.
7. **Fail open or fail closed for a credit control?** → **Fail closed**, with a clear user message and a **config kill switch**.
8. **What's in an ETRM release?** → Four things: **SQL, the jar/scripts, ETRM configuration (migration package), and reference data**.
9. **Why the same build everywhere?** → What you tested is exactly what you ship. Only configuration differs.
10. **Idempotent deployment script?** → Re-runnable with the same result: `IF NOT EXISTS`, `MERGE`, never `DROP` data.
11. **NOLOCK?** → Not a fix. Dirty, missing or duplicated rows in financial numbers. Fix the index; discuss RCSI with the DBA and the vendor.
12. **Parameter sniffing fixes, in order?** → Better index › `OPTION (RECOMPILE)` › `OPTIMIZE FOR` › Query Store plan forcing.
13. **Why separate reporting from the ETRM database?** → Protect transactional and EOD performance; add history and other sources; **always reconcile to official EOD numbers**.
14. **Where does Endur run on Azure?** → App servers on **VMs or vendor-hosted**, DB on **SQL Managed Instance** (or Oracle options); **custom services on AKS**.
15. **What goes on Kubernetes in an ETRM estate?** → Stateless services around it: report APIs, integration adapters, event consumers, scheduled jobs (CronJobs).
16. **Secrets on AKS?** → **Key Vault + CSI driver + workload identity**. No passwords in Git, config maps or pipelines.
17. **GitHub/Azure DevOps to Azure without a stored secret?** → **OIDC federation** to an Entra app with least-privilege roles.
18. **RPO vs RTO?** → RPO = how much data you can lose; RTO = how long you can be down. Agreed with the business, tested in DR drills.
19. **Canary vs blue-green?** → Canary shifts a % of traffic gradually; blue-green switches all at once with instant switch-back.
20. **One NFR people forget on ETRM?** → **The EOD batch window**, measured with 5-year volume growth, not today's volume.

---

## 10–18 min · The design question (practise this one out loud)
**Typical prompt:** *"Middle Office wants deals blocked when they breach counterparty credit limits, and a morning exception report. Design it. We're moving to Azure."*

**Use this 6-step structure every time (say the step names):**
1. **Clarify (2 min)** → Whose limit (BU or **legal entity**)? Which exposure (**notional now, MTM/PFE later**)? Which status change, amendments included? Expired limit = no limit? Override? Audit? Kill switch? Volumes and the latency budget?
2. **Options (2 min)** → Ops Service pre-process (✔ every path, can block) · screen/field script (✘ bypassed by uploads) · post-process alert (✘ too late) · nightly job (report only) · vendor credit module (phase 2 for PFE).
3. **Design (3 min)** → Pre-process plugin = thin glue → **pure-Java rules** → one Dao with **one indexed SQL** (exposure excluding the deal itself + active limit) → **audit every decision** → config table (scope, statuses, **kill switch**). Report = one stored procedure, used by both the Endur task and the AKS service, so they always agree.
4. **NFRs (1 min)** → ≤ 300 ms p95 added at validation; fail closed; report by 07:00 on business days; audit retained 7 years.
5. **Cloud & delivery (2 min)** → SQL MI with failover group; report service on **AKS** (Deployment + **CronJob** with time zone), images in ACR tagged by git SHA, secrets from Key Vault via workload identity, private endpoints, Azure Monitor alerts. Pipeline: PR → tests → image → DEV auto → UAT approval → PROD approval with automatic rollback.
6. **Risks & rollout (1 min)** → Go live **disabled**, smoke test, switch on; rollback ladder: **kill switch (seconds) → deactivate service (minutes) → full backout keeping audit (an hour)**; hypercare 5 days, tune warn %.

**Draw this while you talk:** Trader/Upload/Interface → Ops Service → Plugin → Rules → Dao → SQL MI; beside it: GitHub → ACR → AKS (API + CronJob) → Key Vault, Monitor.

**Follow-ups they will ask (have one line ready):**
- *"Two thousand validations at month end?"* → One indexed query per deal, covering index on (counterparty, current_flag, status, maturity) INCLUDE (position, price); measured in TEST at 5-year volume.
- *"Exposure should be MTM, not notional."* → Rules interface stays; Dao reads the latest valuation results; phase 2 with the credit/risk team.
- *"Three regions?"* → One instance, regional EOD ("follow the sun"); limits on the legal entity are global; the report runs per region in its own time zone (one CronJob per region).
- *"Why not put it all in Kubernetes?"* → Endur's topology is vendor-supported on VMs/hosting; containers suit the small services around it. Don't fight the vendor support model.

---

## 18–25 min · Scenarios
21. **Friday 6 PM, after your release, every deal is blocked.** → Stop the bleeding (**kill switch**), read logs, **what changed** (release/data/config), communicate with a next-update time, fix forward or roll back with evidence. (Real cause in our case study: limits loaded with the wrong `valid_from`.)
22. **EOD batch now misses its window after an upgrade.** → Profile each step, compare to the baseline, parallelise portfolios, incremental valuation, move non-critical reports out, scale compute for the window, then lock a performance regression test into every upgrade.
23. **Vendor upgrade next quarter: your approach?** → Inventory customisations, retire what the new version does natively, **automated valuation regression** (MTM before/after per trade), interface regression, EOD timing test, parallel run, phased cutover.
24. **The DBA refuses your index on the vendor database.** → Raise it through the vendor; show the query, plan and reads; ask for a supported index or rewrite the access path; never add it silently (upgrades can drop or conflict with it).
25. **Migrating on-prem Endur + SQL Server to Azure?** → Landing zone first (network, identity, policy), SQL MI sizing from real workload, latency test between app servers and DB (same region/zone), interfaces re-pointed with a cutover plan, DR tested, rollback = stay on-prem until sign-off.
26. **Two P&L numbers disagree (DWH vs ETRM).** → Official = ETRM EOD. Reconcile by grain (version, date, curve version), find the transformation gap, add an automated daily reconciliation with tolerance and owner.
27. **A trader wants an override for an urgent deal.** → Phase-2 workflow: request → credit approver → time-boxed override reference in a tran info field → the rule accepts it → audited. Never a hidden bypass.
28. **Integration with 60 interfaces is fragile.** → Integration layer, canonical trade model, per-interface owner/SLA/monitoring/retry/reconciliation; event-driven where real-time matters, batch where volume matters.
29. **Security review flags passwords in config.** → Move to Key Vault; workload identity for pods; OIDC for pipelines; rotate; add secret scanning to CI.
30. **The business wants it live next week, testing says 3 weeks.** → Show risk explicitly; offer a smaller scope (e.g. broker check + report first, credit block in warn-only mode), with the kill switch; decision and risk acceptance in writing.

---

## 25–28 min · Leadership & behaviour (answer with STAR: Situation, Task, Action, Result)
31. A time you disagreed with a vendor or senior stakeholder on a design.
32. A production incident you led: what you changed afterwards so it couldn't recur.
33. How you get developers to follow standards without slowing them down (checklist, templates, CI gates).
34. A decision you reversed when new data came in.
35. How you explain a technical risk to a non-technical business owner (use money and time, not jargon).

---

## 28–30 min · Numbers to have ready + questions to ask them
**Numbers:** 30–100 interfaces in a large ETRM · 12–18 months typical implementation · EOD window e.g. 6 PM–10 PM · validation budget ~300 ms p95 · retries 2 then alert · audit retention 7 years · hypercare 5 business days · RTO example 4 h.

**Ask them (pick 3):**
- Which ETRM version are you on, and how far is it customised?
- What's the hardest NFR today: EOD window, interface stability or reporting?
- How do changes reach production today, and what would you like to change about it?
- Is the cloud move decided, and who owns the vendor relationship?
- How will you measure this role's success after six months?

---
*Part of ETRM CODE LAB (github repo, docs/07). Practise the design question out loud twice; that's where architect interviews are won.*
