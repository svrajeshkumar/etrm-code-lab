# Lab setup (Day 1) — 15 minutes

## Option A: Docker (Windows/Mac/Linux)
1. Install Docker Desktop.
2. `docker compose -f setup/docker-compose.yml up -d`
3. Connect with **SSMS** (Windows) or **VS Code + "SQL Server (mssql)" extension**:
   server `localhost,1433`, login `sa`, password from the compose file.

## Option B: SQL Server 2022 Developer edition installed locally (Windows)
Free for development. Choose "Developer" in the installer, then install SSMS.

## Load the lab database (run in order)
```bash
sqlcmd -S localhost,1433 -U sa -P "<pwd>" -C -i sql/01_schema.sql
sqlcmd -S localhost,1433 -U sa -P "<pwd>" -C -i sql/02_reference_data.sql
sqlcmd -S localhost,1433 -U sa -P "<pwd>" -C -i sql/03_seed_trades.sql
sqlcmd -S localhost,1433 -U sa -P "<pwd>" -C -i sql/04_user_tables_cr1042.sql
```
`-C` trusts the container's self-signed certificate (lab only).

Want a bigger book? `python sql/tools/gen_seed.py --deals 20000` then reload 02 and 03.

## Java (Days 4–5)
- JDK 8+ (match your Endur JVM), Maven 3.9+, Eclipse or IntelliJ.
- `mvn -f endur/rules-core test` works for everyone — no Endur needed.
- `endur/plugins` compiles only with your employer's licensed Endur jars: run `setup/install-endur-jars.ps1`.
  **Never push Endur jars, vendor documentation or client data to GitHub.**
