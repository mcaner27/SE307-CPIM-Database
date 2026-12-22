# CPIM database

SE 307 Database Management Systems term project, part 2 (Maltepe University, Fall 2026/27).
CPIM (Capstone Project & Industry Marketplace) manages capstone proposals, team bids, project allocation and milestone grading.

## Files

| File | Content |
|---|---|
| `01_schema.ddl` | 20 tables, 37 foreign keys, 54 CHECK constraints, 8 triggers |
| `02_seed_data.sql` | Synthetic data: 43 students, 10 faculty members, 7 companies, 20 proposals, 11 teams |
| `03_queries.sql` | The 8 business reports |
| `04_integrity_tests.sql` | 19 invalid changes that must be rejected and 1 valid control |
| `Mehmet_Caner_Kahraman_SE307_Term_Project_Part2.pdf` | Technical report |
| `report/` | LaTeX source of the report |

## Running

Requires SQL Server 2017 or later. Run the scripts in numerical order in SSMS or with `sqlcmd`:

```
sqlcmd -S localhost -E -i 01_schema.ddl
sqlcmd -S localhost -E -f 65001 -i 02_seed_data.sql
sqlcmd -S localhost -E -i 03_queries.sql
sqlcmd -S localhost -E -i 04_integrity_tests.sql
```

`01_schema.ddl` creates a database named `CPIM`. If it already exists, the project tables in it are dropped and rebuilt.

`sqlcmd` 18 may also need `-C` to trust a local server certificate.

## Status

The scripts were tested on Babelfish for PostgreSQL 5.6, a T-SQL compatible engine. The run on Microsoft SQL Server is still open; the remaining steps are listed in [YAPILACAKLAR.md](YAPILACAKLAR.md) (Turkish).

## Team

Engin Ünal, Mehmet Caner Kahraman, Kutay Metin, Eymen Elber Yıldız
