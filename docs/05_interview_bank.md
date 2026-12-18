# Interview bank · 35 questions by level (answers are what we cover on camera)

## Tester / support (Days 1–2)
1. Difference between `tran_num` and `deal_tracking_num`? → version vs business deal; amendments create new tran_num.
2. Why filter `current_flag = 1`? → otherwise old versions double count.
3. How do you prove a report is right? → reproduce it in SQL, reconcile counts and totals, explain each difference.
4. A field on the deal screen — how do you find its table? → GUI trace with Extended Events on TEST, `sys.columns` search.
5. Positive twin of a negative test? → fix the data, re-run, show it passes.
6. BU vs LE? → business unit trades, legal entity carries credit/legal; credit limits sit on LE.
7. What is tran info? → user-defined deal fields stored as text rows; cast carefully.

## Developer (Days 3–6)
8. JVS Table memory — why destroy? → native memory outside Java GC; leaks kill long-running services.
9. Why `Query.tableQueryInsert` over `IN (...)`? → large lists, plan reuse, SQL length limits; always clear.
10. JVS vs OC — three differences? → entry point/annotations, 1- vs 0-based, checked vs unchecked errors.
11. Where would you block a deal on validation? → Ops Service pre-process; covers every entry path.
12. Pre-process vs post-process? → pre can block, adds latency; post reacts after commit.
13. How do you unit test Endur code? → move rules to plain Java, keep plugin as glue, test rules in CI.
14. What is the N+1 problem in Endur code? → one API/SQL call per deal in a loop; replace with set-based.
15. Kill switch — why? → turn off behaviour via config in seconds, no release.
16. SARGable? → predicate that can seek an index; no functions on the column.
17. Implicit conversion in a plan? → VARCHAR column vs NVARCHAR parameter; JDBC sends Unicode by default.
18. Covering index? → keys for WHERE/JOIN, INCLUDE for SELECT; removes key lookups.
19. Parameter sniffing — fixes? → index, OPTION(RECOMPILE), OPTIMIZE FOR, Query Store forcing; trade-offs.
20. Is NOLOCK a fix? → no; dirty/duplicate/missing rows in financial numbers.
21. Allegro equivalent of an Ops Service? → C# class event extension on the business object.

## BA (Day 5)
22. Turn "stop deals over limit" into requirements → whose limit, which exposure, which status, amendments, boundary, override, audit.
23. Functional vs non-functional for CR-1042? → FR-1..8 vs latency, fail-closed, report time, retention.
24. Write one Gherkin scenario for a breach.
25. What goes in "open points"? → decisions not yet made, with owner and date.

## Solution architect (Days 5–7)
26. Options for where logic lives + why you chose one.
27. Fail open or fail closed for a credit control? → closed, with kill switch and clear message.
28. Same build to every environment — why? → what you tested is what you ship.
29. Rollback plan for a blocking control? → config switch → deactivate service → backout; keep audit.
30. How do you move Endur config between environments? → migration packages (e.g. CMM) from the source env, versioned, reviewed.
31. Never add an index to a vendor DB without…? → vendor/DBA process; upgrade impact.
32. Reporting separation? → protect transactional performance; reconcile to official numbers.
33. What do you monitor in hypercare? → block/warn counts, latency p95, errors, business feedback.
34. Production incident: trades stuck in Pending after release — first 15 minutes? → stop the bleeding (switch), logs, last change, comms.
35. How would CR-1042 move from notional to MTM/PFE exposure? → phase 2: read simulation results / credit module; rules interface unchanged.
