# ALabFailureAnalysis: Roper IPA Machine Failure Analysis

MIT 15.572 Analytics Lab, Fall 2026 · Varun Ram Narayanan

Code for the **Roper IPA Machine Failure Analysis Report** (`report/IPA_Machine_Failure_Analysis_Report.pdf`):
what fails in IPA's machines, where machine faults concentrate, why, and how service tickets respond.

> **No data is included.** The analysis runs on IPA's clearView SQLite export
> (`ipa_transaction_events_202508_202608.db`) and Salesforce case export, which are confidential
> and available only to authorized users. Notebook outputs have been cleared.

## Contents

| Report reference | File | What it covers |
|---|---|---|
| Notebook 01 | [`sql/01_failure_analysis.sql`](sql/01_failure_analysis.sql) | Every SQL query behind the report, in report order: customer machines, failure categories, families, top codes, stock-out rates, machine rankings, worst 10%, fault kinds, persistence, service gap, never-ticketed machines, repeat tickets, and the daily table for the repair analysis |
| Notebook 02 | [`notebooks/02_failure_analysis.ipynb`](notebooks/02_failure_analysis.ipynb) | Worst-10% analysis, fault kinds, service gap, persistence, never-ticketed machines, repairs (fault rate before and after a ticket) and repeat tickets, on unplanned tickets |
| Report | [`report/`](report/) | LaTeX source, figures, and the scripts that draw them |

The notebook also contains exploratory analyses that are not in the final report
(for example, the priority list and the customer-clustering test); the report's Results section lists what was used.

## How to run

1. **Install Python 3** and the packages:
   ```bash
   pip install -r requirements.txt
   ```
2. **Run the SQL** in `sql/01_failure_analysis.sql` against your local copy of the database
   (in DBeaver or `sqlite3`), top to bottom. Parts A-I follow the report's sections; each query
   says what it does, which figure it feeds, and the expected result. It creates the views
   `devices_excl_internal`, `customer_machines`, `tickets` and `report_types`, and the tables
   `code_buckets`, `device_code_totals`, `device_half_faults`, `machine_rankings` and
   `device_day_faults`. Steps marked [SLOW] read all 118 million transactions once.
3. **Open the notebook** `notebooks/02_failure_analysis.ipynb`, set `DB_PATH` and `DATA_DIR`
   in the first code cell to your local paths, and run all cells. The first run builds a daily
   fault table from the 118 million transactions (minutes with DuckDB, much longer with SQLite)
   and saves it for reuse.

## Key definitions

- **Customer machine:** a device with at least one transaction, excluding IPA's internal, test and warehouse units.
- **Machine fault:** a mechanical (including doors, per IPA) or electronics failure code.
- **Ranked machine:** at least 1,000 uses in the year, in a machine type with at least 20 such machines.
- **Worst 10%:** the tenth of each type's ranked machines with the highest fault rate.
- **Unplanned ticket:** every Salesforce case except planned work (Preventative Maintenance, Installation, Install Case), cancelled requests and duplicates: 7,186 of 7,471.

Full definitions are in Section 2 of the report.

## Rebuilding the figures

The report's figures are drawn from the summary results with the scripts in `report/scripts/`:
```bash
cd report
python scripts/make_figures.py        # failure categories, codes, worst 10%, fault kinds, service gap, persistence
python scripts/make_stockout_fig.py   # stock-outs (from the team's stock-out analysis)
python scripts/make_ticket_figs.py    # repairs and repeat tickets (unplanned)
```

## Confidentiality

Do not commit the database, extracts, saved tables (`*.pkl`, `*.csv`) or notebook outputs;
`.gitignore` excludes them. Machine-level outputs (rankings, priority lists) contain customer
site information and were shared with IPA separately.
