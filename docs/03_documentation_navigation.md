# Where to look, what to look for, how to look (Day 1)

Endur documentation is not on Google. Seniors are fast because they know **five sources** and the
**order** to use them.

| # | Source | What it answers | How to search it |
|---|---|---|---|
| 1 | **Your own codebase** (Git / script repository in Endur) | "How do *we* already do X?" | grep for the API you need (`runSQL`, `AbstractTradeProcessListener`, `tableQueryInsert`). Existing working code beats any manual |
| 2 | **OC / JVS Javadoc** shipped with your Endur install | Exact class & method names for your version | Search the enum first (`EnumTransactionFieldId`, `EnumScriptCategory`), then the factory that returns the object |
| 3 | **Endur product help** (installed help / vendor portal) | How a screen, service or workflow behaves | Search the screen name exactly as shown in the GUI |
| 4 | **The database** | Where a field is stored, real values | Trace the GUI (`sql/xevents/trace_gui_session.sql`), `sys.columns` search, then `SELECT TOP 5` |
| 5 | **Vendor support portal / knowledge base** (customer login) | Known bugs, release notes, patches | Search error text in quotes + your version |

## The 3-question method for any new task
1. **Where does the data live?** (source 4) → write the SQL first.
2. **What hook does the framework give me?** (sources 1-2) → script category / plugin base class; dump `argt` (`ArgtExplorer`).
3. **What does "done" look like?** (FRD acceptance criteria) → write the test before the code.

## What NOT to do
- Copy vendor docs, jars or client data into GitHub, ChatGPT-style tools or blogs.
- Trust a forum's field id over your Javadoc.
- Run a GUI trace on production without DBA approval.
