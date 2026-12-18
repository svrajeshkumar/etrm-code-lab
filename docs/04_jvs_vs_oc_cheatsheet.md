# JVS ↔ OpenComponents cheat sheet (Days 3–4)

Names are the commonly used ones; confirm each in your version's Javadoc.

| Concept | JVS (`com.olf.openjvs`) | OpenComponents (`com.olf.openrisk.*`, `com.olf.embedded.*`) |
|---|---|---|
| Entry point | `implements IScript` → `execute(IContainerContext)` | `extends AbstractGenericScript` → `Table execute(Context, ConstTable)` |
| Script type | chosen in the script/task definition | `@ScriptCategory({EnumScriptCategory.Generic})`, `OpsSvcTrade`, ... |
| Arguments / result | `context.getArgumentsTable()` / `getReturnTable()` | method parameters / return value |
| Ops Service pre-process | argt + `OpService.serviceFail(...)` | `AbstractTradeProcessListener.preProcess(...)` → `PreProcessResult.succeeded()/failed(msg)` |
| Run SQL | `DBaseTable.execISql(table, sql)` + return code | `context.getIOFactory().runSQL(sql)` returns a Table |
| New table | `Table.tableNew("name")` | `context.getTableFactory().createTable("name")` |
| Free memory | `table.destroy()` in `finally` | `table.dispose()` in `finally` / try-with-resources |
| Row index | **1-based** | **0-based** |
| Errors | checked `OException`, int return codes | unchecked exceptions |
| Deal object | `Transaction.retrieve(tranNum)` | `context.getTradingFactory().retrieveTransactionById(id)` |
| Tran info | `tran.getField(TRANF_FIELD..., 0, "Broker")` style | `tran.getField("Broker").getValueAsString()` |
| User table | `DBUserTable` functions | `context.getIOFactory().getUserTable("USER_x")` → `insertRows(t)` |
| Id lists in SQL | `Query.tableQueryInsert` → `query_result` → `Query.clear` | same table pattern, or set-based SQL |
| Debug print | `OConsole.oprint` | `session.getDebug().printLine(...)` / shop logger |

## Code review checklist (print it)
- [ ] Every table created is destroyed/disposed in `finally`
- [ ] Every `tableQueryInsert` has a `Query.clear`
- [ ] No hard-coded status / party / portfolio IDs
- [ ] No API call or SQL inside a per-deal loop that could be one set-based call
- [ ] Return codes checked (JVS) / exceptions carry context (OC)
- [ ] User-facing message says what to do next
- [ ] Logs: start, counts, timings, decision — not the whole table
- [ ] Business rules in plain Java with unit tests
