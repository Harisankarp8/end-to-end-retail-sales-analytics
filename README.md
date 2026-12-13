# End-to-End Retail Sales Analytics

**Harisankar P** · [GitHub](https://github.com/Harisankarp8) · Independent portfolio project

This project traces **99,441 orders** from nine Olist files through Python ETL, PostgreSQL analysis and Excel and Power BI dashboards. It examines what drove sales growth, where delivery risk is concentrated and which customer groups returned.

How should a marketplace plan capacity when sales grow but basket size barely moves? Across January–July 2017 and January–July 2018, delivered merchandise grew **161.59%**, order volume grew **160.78%** and basket value grew **0.31%**. Prioritize dispatch capacity and monitor late deliveries by region.

[Executive brief](docs/executive_business_summary.md) · [Evidence](docs/business_insights.md) · [Action plan](docs/business_recommendations.md) · [KPI definitions](docs/kpi_dictionary.md)

Orders | Delivered | Delivered merchandise | Basket | Repeat buyers | Late among known
---:|---:|---:|---:|---:|---:
99,441 | 96,478 | R$13,221,498.11 | R$137.04 | 3.00% | 6.85%

## From source to decision
[Olist’s Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) contains anonymized transactions from Brazilian marketplaces. The figures above cover the observed sample. Merchandise excludes freight, repeat buyers have at least two delivered orders, and the late rate excludes 1,381 unknown outcomes. São Paulo accounted for 38.33% of delivered merchandise. Test peak staffing there and track backlog and late rate before expanding. No operational impact has been measured.

## Scale and validation

| Area | Verified historical result |
|---|---|
| Python ETL | 1,530,022 source rows across nine files |
| PostgreSQL | 669,215 core rows across ten tables |
| Customers and sellers | 93,358 delivered buyers and 2,970 active sellers |
| Orders | 97.02% delivered |
| Excel | 23 worksheets, 15 Power Query queries and 13 KPI checks |
| Power BI | Three pages, 15 KPI cards, seven charts and six slicers |
| Quality | 41 passing automated tests |

## Architecture
~~~mermaid
flowchart LR
 A[Olist ZIP] --> B[Python and pandas]
 B --> C[PostgreSQL 18 staging and core]
 C --> D[Analytics views and 40 SQL queries]
 D --> E[Python notebook]
 C --> E
 B --> F[Excel Power Query and pivots]
 B --> G[Private CSVs and Power BI Import]
~~~

Purchases span September 2016 to October 2018. Python validates the nine source files, normalizes geography and product categories, and separates exceptions. PostgreSQL stages the extracts and enforces keys in the core schema. Two items joined directly to two payments would produce four rows. Aggregating each side to one row per order prevents inflated totals. Ten core tables and nine analytics views support sales, cohorts, segments, products, geography, sellers, delivery, tenders and reviews. [Forty SQL business queries](sql/) cover these decisions.

- **Python EDA** · The [source notebook](notebooks/retail_sales_source.ipynb) combines a read-only PostgreSQL transaction with SQL exports to explore growth, buyer behavior and fulfillment. The prior run produced 20 charts.
- **Excel** · Power Query, PivotTables and PivotCharts support operational checks. The timeline and state slicer update the selection strip only. The prior workbook passed 13 checks after reopening.
- **Power BI** · Desktop imports five local CSVs. Orders filters Items, Buyers and Payments. The separate Snapshot table keeps repeat count, repeat rate and matched growth fixed across filters. Executive Overview, Sales & Customers and Operations use built-in aggregations. A prior 2017 selection matched Excel at R$5,962,902.01. Standalone PBIX reopening remains unresolved.

### Automated checks
Use scripts/run_eda.py for the notebook. It selects the current Python interpreter, supplies the kernel identity check and creates a private executable copy on first run. The original environment passed 29 data tests and 12 database tests. The SQL export check compared headers and row counts. See [KPI reconciliation](docs/final_kpi_validation.md) for selected value comparisons. A full clean-machine run remains unverified.

~~~mermaid
erDiagram
 CUSTOMERS ||--o{ ORDERS : places
 ORDERS ||--o{ ITEMS : contains
 ORDERS ||--o{ PAYMENTS : receives
 ORDERS ||--o{ REVIEWS : receives
 PRODUCTS ||--o{ ITEMS : classifies
 SELLERS ||--o{ ITEMS : supplies
~~~
Conceptual subset. Repeat analysis uses the persistent buyer key.

## Database performance

[Benchmark runner](scripts/benchmark_retail.py) · Eight analytical queries were each measured three times using PostgreSQL EXPLAIN ANALYZE with buffers. Median execution ranged from 150.710 ms to 1,002.033 ms on the original machine. Temporary writes in Q18 warrant investigation. These timings are a baseline, with no claimed speedup.

## Reproduce locally
Use a fresh Windows checkout with Python 3.13.17, PostgreSQL 18, PowerShell and optional existing desktop Excel and Power BI installations. Excel automation requires licensed desktop Excel. Obtain the original [Olist archive](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) separately as data/raw/olist.zip. See [attribution and restrictions](docs/data_licensing.md). Keep the ZIP intact. The pipeline expects SHA-256 967e41e04fc306fe604e2a693f488995a8b41e5047418f8a5c8e4abd6deca784. Stop on a mismatch and check the provider version.

Run from the project root in PowerShell. Stop after any failing command. The synthetic checks can run before obtaining the data.

~~~powershell
python -m venv .venv
$py = (Resolve-Path .venv/Scripts/python.exe).Path
& $py -m pip install -r requirements.txt
& $py -B -m unittest discover -s tests -p test_data_quality.py -k Synthetic
New-Item -ItemType Directory -Force -Path data/raw,outputs,.runtime | Out-Null
# Place the provider ZIP in data/raw/olist.zip before continuing.
Get-FileHash data/raw/olist.zip -Algorithm SHA256
& $py scripts/profile_olist.py
# Two passes produce the previous and current manifests.
& $py scripts/clean_olist.py
& $py scripts/clean_olist.py
& $py scripts/validate_olist.py
# validate_olist runs the 29 data checks.
~~~

Provision a dedicated UTF8 PostgreSQL 18 cluster on loopback port 5433. Adapt the guarded data-directory literal in scripts/retail_db.py to the verified new cluster. Review database/bootstrap and .env.example first. Bootstrap requires local administrative access and generates private settings. Run only on a new target. Load only into the isolated project database.

~~~powershell
& $py scripts/bootstrap_database.py
& $py scripts/load_database.py
# The second invocation must report verify-only and zero rows inserted.
& $py scripts/load_database.py
& $py scripts/validate_database.py
& $py -m unittest discover -s tests -p test_database.py
& $py scripts/run_business_analysis.py
& $py scripts/run_eda.py
# Optional Excel automation prepares its own inputs.
$env:RETAIL_PYTHON = $py
& ./scripts/build_excel_dashboard.ps1
& $py scripts/build_retail_report.py
~~~

These report creation commands are for new local installations only. The report builder requires outputs/retail_bi to be absent. Open the generated PBIP under outputs/retail_bi in Desktop with project support enabled. Verify private CSV paths, refresh locally and check [reference values](docs/final_kpi_validation.md). Use a fresh destination for rebuilds. Keep all caches private.

Optional profiling after SQL exports uses scripts/benchmark_retail.py with a destination directory argument. Create docs and private subfolders inside a fresh ignored output directory first. Profiling executes queries against the dedicated local database.

## Repository guide
scripts contains ETL and report builders, database contains schema and validation SQL, sql contains nine analytical groups, notebooks holds source, excel/power_query contains M, tests holds regression checks and docs explains decisions.

## Limitations

[Quality review](docs/final_quality_assurance.md) · The accepted Power BI report imports local CSV files and contains no custom DAX measures. Stage 8E was skipped at the project owner’s request. Repeat count, repeat rate and comparable growth are fixed snapshots. Standalone PBIX reopening remains unresolved. Backup restoration and full clean-machine reproduction remain untested.

Historical observations have incomplete boundary periods. Profit and explicit discount information are unavailable. The recommendations are proposals with no measured implementation impact.

## Licensing

[MIT](LICENSE) applies to original software and accompanying original technical documentation within the [attribution scope](ATTRIBUTION.md). [Olist data terms](DATA_LICENSE.md) remain CC BY-NC-SA 4.0. No datasets, cached dashboards or screenshots are distributed.
