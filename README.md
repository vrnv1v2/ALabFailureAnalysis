# ALabFailureAnalysis: Roper IPA Machine Failure Analysis

MIT 15.572 Analytics Lab, Fall 2026 · Varun Ram Narayanan · 1st place of 20 teams

Code behind the machine failure analysis and the weekly early-warning models for Roper IPA's scrub and linen
dispensing machines: what fails, where machine faults concentrate, why the worst machines are the worst, how
service responds, and which machines are likely to start failing next week. This work is Section 4 and
Appendix A of the team's final report, and the standalone report in `report/`.

> **No data is included.** The analysis runs on IPA's clearView SQLite export
> (`ipa_transaction_events_202508_202608.db`, 118 million transactions, Aug 2025 – Aug 2026) and the
> Salesforce case export, which are confidential and available only to authorized users.
> Notebook outputs have been cleared.

## Contents

| File | What it covers |
|---|---|
| [`sql/01_failure_analysis.sql`](sql/01_failure_analysis.sql) | Every SQL query behind the failure analysis, in report order: customer machines, failure categories, top codes, stock-outs, machine rankings, worst 10%, fault kinds, persistence, service gap, repeat tickets, and the daily table used by the notebooks |
| [`notebooks/02_failure_analysis.ipynb`](notebooks/02_failure_analysis.ipynb) | **Part I–II:** worst-10% analysis, fault kinds, the error code that sets each model's worst machines apart, service gap, persistence, repairs (fault rate before and after an unplanned ticket) and repeat tickets. **Part III:** why the worst 10% are the worst (load, site clustering, Linen Centers vs scrubEx before and after repairs, service response) and what IPA can do |
| [`notebooks/03_early_warning_models.ipynb`](notebooks/03_early_warning_models.ipynb) | Weekly early-warning models: which machines working normally this week will start a bad week next week. Separate models for machine faults, stock-outs and usage problems (`FAILURE_SET`), feature selection on validation weeks, comparison with a simple rule, guaranteed-recall lists (conformal prediction) and the weekly lists |
| [`report/`](report/) | Standalone failure analysis report (PDF and LaTeX source), figures, and the scripts that draw them |

## Key findings

- About 1 in 15 uses fails. Stock-outs are 41% of failures and mechanical faults 39%; doors are about 78% of mechanical faults.
- In most models, the worst 10% of machines cause 30–59% of machine faults and fault 4–12 times as often as the rest. In each model, one error code (and the part behind it) sets them apart.
- 25–68% of the worst machines were still the worst six months later (10% by chance). 53% of ranked machines had no ticket all year and carry 37% of machine faults.
- Load does not explain the worst machines, and location explains little (three sites stand out). On Linen Centers the worst machines are chronic and usually still bad after a repair; on scrubEx, repairs work but come late.
- Flagging the top 5% of machines each week, the machine-fault model caught 38% of upcoming bad weeks on held-out months, against 23% for flagging last week's worst machines.

These are associations; acting on them should be trialled first.

## How to run

1. **Install Python 3** and the packages:
   ```bash
   pip install -r requirements.txt
   ```
2. **Run the SQL** in `sql/01_failure_analysis.sql` against your local copy of the database (in DBeaver or
   `sqlite3`), **one part at a time**, top to bottom. Each query says what it does and which figure it feeds.
   Steps marked [SLOW] read all 118 million transactions once.
3. **Failure analysis:** open `notebooks/02_failure_analysis.ipynb`, set `DB_PATH` and `DATA_DIR` in the
   first code cell to your local paths, and run all cells. The first run builds a daily fault table
   (minutes with DuckDB, much longer with SQLite) and saves it for reuse. Part III needs the tables built
   in Parts I and II.
4. **Early-warning models:** open `notebooks/03_early_warning_models.ipynb`, set the paths in Section 1,
   choose `FAILURE_SET` (`"machine"`, `"stockout"` or `"usage"`) and `WEEKS_AHEAD`, and run all cells.
   Run it once per model. To refresh, move `TRAIN_END` and `TEST_START` forward and check that the model
   still beats the simple rule and that achieved recall stays at or above the guarantee.

## Key definitions

- **Customer machine:** a device with at least one transaction, excluding IPA's internal, test and warehouse units (6,636 machines).
- **Machine fault:** a mechanical (including door faults, per IPA) or electronics failure code. Stock-outs and user errors are excluded.
- **Ranked machine:** at least 1,000 uses in the year, in a machine type with at least 20 such machines.
- **Worst 10%:** the tenth of each type's ranked machines with the highest machine faults per use.
- **Unplanned ticket:** every Salesforce case except planned work (Preventative Maintenance, Installation, Install Case), cancelled requests and duplicates: 7,186 of 7,471.
- **Bad week (models):** a machine's failure rate at least 3 times its type's normal rate (from training weeks only) and at least 10 failures.

## Rebuilding the figures

The standalone report's figures are drawn from the summary results with the scripts in `report/scripts/`:
```bash
cd report
python scripts/make_figures.py        # failure categories, codes, worst 10%, fault kinds, service gap, persistence
python scripts/make_stockout_fig.py   # stock-outs
python scripts/make_ticket_figs.py    # repairs and repeat tickets (unplanned)
```

## Confidentiality

Do not commit the database, extracts, saved tables (`*.pkl`, `*.csv`) or notebook outputs; `.gitignore`
excludes the data files, and outputs must be cleared before committing. Machine-level outputs (rankings,
hotspot sites, weekly lists) contain customer site information and are shared with IPA separately.
