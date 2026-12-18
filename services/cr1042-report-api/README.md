# cr1042-report-api (Day 7)

The CR-1042 07:00 exception list as a small containerised service, the kind of thing that lives on AKS next to an ETRM.
Endur keeps its own scheduled task (Day 5). This service shows the cloud-native version of the same output,
reading the **same stored procedure** so both always agree.

```bash
pip install -r requirements.txt pytest httpx
pytest tests                          # no database needed
docker build -t cr1042-report .
docker run -p 8080:8080 -e SQL_SERVER=host.docker.internal -e SQL_USER=sa -e SQL_PASSWORD='EtrmLab!2026' cr1042-report
curl "localhost:8080/exceptions?asof=2026-12-11"
```
