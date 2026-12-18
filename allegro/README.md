# Allegro corner (Day 6)

| Topic | Endur | Allegro Horizon |
|---|---|---|
| Language | Java (JVS, OpenComponents) | C# / .NET |
| Hook point for "block on validate" | Ops Service pre-process on trade status | Class event extension on the trade object |
| Screen changes | Trade Manager configuration / field scripts | Visual Model + Data Model |
| Reporting | Report Builder, OC scripts, DWH | SSRS on SQL Server (Crystal/Spotfire in some shops) |
| Database | Oracle or SQL Server | SQL Server (most installs) |
| Deployment | Migration tooling (e.g. CMM) + jar/script import | Extension assemblies + configuration migration per your Allegro version |

`Cr1042TradeValidationExtension.cs` is **illustrative**: the SDK types are placeholders because the real
Allegro SDK is licensed. The design point: the CR-1042 rules and SQL stay the same; only the adapter changes.
That is how an architect protects a business rule from a platform change.
