/* =====================================================================================
   ALabFailureAnalysis · Notebook 01: all SQL queries behind the
   "Roper IPA Machine Failure Analysis Report"

   WHAT THIS FILE IS
   One SQL script with every query that produces a number or figure in the report.
   Run it top to bottom in DBeaver (or sqlite3) on the clearView SQLite export:
       ipa_transaction_events_202508_202608.db
   Tables used: transaction_events, devices, transaction_codes, SalesForce.
   No data is stored in this repository.

   !! RUN ONE PART AT A TIME. Do not select the whole file and execute it: several parts
   !! start by deleting and rebuilding a table (e.g. machine_rankings), and a later error would
   !! leave that table missing. The [SLOW] steps use CREATE TABLE IF NOT EXISTS, so they do
   !! nothing if their table already exists (drop it yourself first to rebuild it).
   Tables and views this file creates: devices_excl_internal, customer_machines, fault_codes,
   device_code_totals, device_half_faults, tickets, machine_rankings, report_types, device_day_faults.
   (It does not use or change any other table, e.g. an older code_buckets.)

   HOW IT IS ORGANISED
     PART A  Setup: customer machines, code categories, summary tables, unplanned tickets
     PART B  What fails and how often          (Results: failure categories, top codes;  Figures 2-3)
     PART C  Stock-out rates by type            (Results: stock-outs;                     Figure 4a)
     PART D  Ranking machines within each type  (creates table machine_rankings)
     PART E  Where machine faults concentrate   (Results: worst 10%, fault kinds;         Figures 5-6)
     PART F  Persistence across the two halves  (Results: persistence;                    Figure 7a)
     PART G  Service gap and never-ticketed     (Results: service gap, never ticketed;    Figures 7b, 8)
     PART H  Repeat tickets                     (Results: repeat tickets;                 Figure 10)
     PART I  Daily table for the repair analysis (used by notebooks/02_failure_analysis.ipynb)

   Steps that read all 118 million transactions are marked [SLOW]; each runs once.
   Expected results from the report are given as "Expected:" so each step can be checked.
   ===================================================================================== */


/* =====================================================================================
   PART A · SETUP
   ===================================================================================== */

-- A1. Customer machines ------------------------------------------------------------------
-- What: every device except IPA's internal, test and warehouse units:
--       309 devices on the internal host with no location name, 5 at the Ricoh Tucker
--       Training Facility, and 1 at IPA Engineering.
-- Report: Definitions "Customer machine"; Results "Customer machines".
CREATE VIEW IF NOT EXISTS devices_excl_internal AS
SELECT *
FROM devices
WHERE NOT (clearview_url LIKE '%ipa-production.thinkipa.net%'
           AND TRIM(COALESCE(location_name, '')) = '')
  AND location_name NOT LIKE 'Ricoh Americas Corporation%'
  AND location_name <> 'IPA Engineering';
-- (Exactly the project's original definition. IF NOT EXISTS keeps an existing view unchanged.)

-- A2. Customer machines with their type and family ----------------------------------------
-- What: adds a clean machine type and the family (inferred from the codes each type records):
--       alEx Linen Center = mlc*, alex2.0*; scrubBank = sbsx*; alEx SD = sd*, *alexsd*; scrubEx = scrubex*.
DROP VIEW IF EXISTS customer_machines;
CREATE VIEW customer_machines AS
SELECT d.*,
       LOWER(TRIM(COALESCE(d.machine_type, ''))) AS mtype,
       CASE
         WHEN LOWER(TRIM(d.machine_type)) LIKE 'mlc%' OR LOWER(TRIM(d.machine_type)) LIKE 'alex2.0%' THEN 'alEx Linen Center'
         WHEN LOWER(TRIM(d.machine_type)) LIKE 'sbsx%' THEN 'scrubBank'
         WHEN LOWER(TRIM(d.machine_type)) LIKE 'sd%' OR LOWER(TRIM(d.machine_type)) LIKE '%alexsd%' THEN 'alEx SD'
         WHEN LOWER(TRIM(d.machine_type)) LIKE 'scrubex%' THEN 'scrubEx'
         ELSE 'Unknown'
       END AS family
FROM devices_excl_internal d;

-- A3. Failure categories and fault kinds (Table 1 of the report) ---------------------------
-- What: maps every result code to its category; mechanical and electronics codes also get a
--       fault kind. Door codes count as mechanical faults, as IPA advised.
--       Fault kinds (report names):
--         door_blocked     = "Door blocked or did not open"    15, 81, 11
--         door_left_open   = "Door left open or not closed"    20, 30, 41-48, 56, 57, 79, 80
--         door_not_locked  = "Door lock fault"                 02, 26, 27, 58, 59
--                            (on Linen Centers this is code 26, open-door dispense)
--         other_mechanical = arm, slot, scale, switches        14, 16, 17, 18, 31-35, 66, 67
--         electronics      = 05, 13, 25
-- Note: named fault_codes (not code_buckets) so it does not overwrite the project's original
--       code_buckets table, which has a different layout (4 columns).
DROP TABLE IF EXISTS fault_codes;
CREATE TABLE fault_codes (transaction_code TEXT PRIMARY KEY, bucket TEXT, fault_kind TEXT);
INSERT INTO fault_codes VALUES
 ('03','Stock-out',NULL), ('77','Stock-out',NULL),
 ('15','Mechanical','door_blocked'), ('81','Mechanical','door_blocked'), ('11','Mechanical','door_blocked'),
 ('20','Mechanical','door_left_open'), ('30','Mechanical','door_left_open'),
 ('41','Mechanical','door_left_open'), ('42','Mechanical','door_left_open'), ('43','Mechanical','door_left_open'),
 ('44','Mechanical','door_left_open'), ('45','Mechanical','door_left_open'), ('46','Mechanical','door_left_open'),
 ('47','Mechanical','door_left_open'), ('48','Mechanical','door_left_open'), ('56','Mechanical','door_left_open'),
 ('57','Mechanical','door_left_open'), ('79','Mechanical','door_left_open'), ('80','Mechanical','door_left_open'),
 ('02','Mechanical','door_not_locked'), ('26','Mechanical','door_not_locked'), ('27','Mechanical','door_not_locked'),
 ('58','Mechanical','door_not_locked'), ('59','Mechanical','door_not_locked'),
 ('14','Mechanical','other_mechanical'),
 ('16','Mechanical','other_mechanical'), ('17','Mechanical','other_mechanical'), ('18','Mechanical','other_mechanical'),
 ('31','Mechanical','other_mechanical'), ('32','Mechanical','other_mechanical'), ('33','Mechanical','other_mechanical'),
 ('34','Mechanical','other_mechanical'), ('35','Mechanical','other_mechanical'), ('66','Mechanical','other_mechanical'),
 ('67','Mechanical','other_mechanical'),
 ('04','User behavior',NULL), ('19','User behavior',NULL), ('60','User behavior',NULL),
 ('61','User behavior',NULL), ('78','User behavior',NULL),
 ('01','Incomplete transaction',NULL),
 ('76','Operational',NULL),
 ('05','Electronics','electronics'), ('13','Electronics','electronics'), ('25','Electronics','electronics'),
 ('28','Undefined',NULL);
-- Any other non-00 value (e.g. '=' or 30462084) is an invalid value: 6 rows in total.

-- A4. [SLOW] Uses per machine per result code, whole year ------------------------------------
-- What: the main summary table; almost every later query reads this instead of the 118M rows.
CREATE TABLE IF NOT EXISTS device_code_totals AS
SELECT external_device_id, TRIM(transaction_code) AS transaction_code, COUNT(*) AS n
FROM transaction_events
GROUP BY 1, 2;
CREATE INDEX IF NOT EXISTS idx_dct_device ON device_code_totals(external_device_id);

-- A5. [SLOW] Uses and machine faults per machine in each half of the year ---------------------
-- What: for the persistence analysis (Part F) and active days. Halves: before / from Feb 1st, 2026.
CREATE TABLE IF NOT EXISTS device_half_faults AS
SELECT t.external_device_id,
       CASE WHEN SUBSTR(t.transaction_date_local, 1, 10) < '2026-02-01' THEN 1 ELSE 2 END AS half,
       COUNT(*) AS txns,
       SUM(CASE WHEN b.bucket IN ('Mechanical', 'Electronics') THEN 1 ELSE 0 END) AS machine_faults,
       COUNT(DISTINCT SUBSTR(t.transaction_date_local, 1, 10)) AS active_days,
       MIN(SUBSTR(t.transaction_date_local, 1, 10)) AS first_day,
       MAX(SUBSTR(t.transaction_date_local, 1, 10)) AS last_day
FROM transaction_events t
LEFT JOIN fault_codes b ON TRIM(t.transaction_code) = b.transaction_code
GROUP BY 1, 2;

-- A6. Service tickets with parsed dates and the unplanned flag --------------------------------
-- What: one row per Salesforce case. Dates are DD-MM-YYYY HH:MM in the export and are
--       converted to YYYY-MM-DD HH:MM. Unplanned = every case except planned work
--       (Preventative Maintenance, Installation, Install Case), cancelled requests and duplicates.
-- Expected: 7,471 cases; 23 planned, 247 cancelled, 15 duplicates; 7,186 unplanned.
DROP VIEW IF EXISTS tickets;
CREATE VIEW tickets AS
SELECT TRIM("Serial #") AS external_device_id,
       "Case Number" AS case_number,
       TRIM(COALESCE("Trouble Code Category", '')) AS category,
       SUBSTR("Date/Time Opened", 7, 4) || '-' || SUBSTR("Date/Time Opened", 4, 2) || '-' ||
         SUBSTR("Date/Time Opened", 1, 2) || SUBSTR("Date/Time Opened", 11) AS opened,
       CASE WHEN TRIM(COALESCE("Trouble Closed Date/Time", '')) = '' THEN NULL ELSE
         SUBSTR("Trouble Closed Date/Time", 7, 4) || '-' || SUBSTR("Trouble Closed Date/Time", 4, 2) || '-' ||
         SUBSTR("Trouble Closed Date/Time", 1, 2) || SUBSTR("Trouble Closed Date/Time", 11) END AS closed,
       CASE
         WHEN LOWER(COALESCE("Case Record Type",'') || ' | ' || COALESCE("Trouble Code",'') || ' | ' ||
                    COALESCE("Trouble Code Category",'') || ' | ' || COALESCE("Trouble Code Sub Category",'') || ' | ' ||
                    COALESCE("Status",'')) LIKE '%preventative maintenance%'
           OR LOWER(COALESCE("Case Record Type",'') || ' | ' || COALESCE("Trouble Code",'') || ' | ' ||
                    COALESCE("Trouble Code Category",'') || ' | ' || COALESCE("Trouble Code Sub Category",'') || ' | ' ||
                    COALESCE("Status",'')) LIKE '%installation%'
           OR LOWER(COALESCE("Case Record Type",'')) LIKE '%install case%'                    THEN 'planned'
         WHEN LOWER(COALESCE("Trouble Code Category",'') || ' ' || COALESCE("Status",'')) LIKE '%cancel%'    THEN 'cancelled'
         WHEN LOWER(COALESCE("Trouble Code Category",'') || ' ' || COALESCE("Status",'')) LIKE '%duplicate%' THEN 'duplicate'
         ELSE 'unplanned'
       END AS ticket_type
FROM SalesForce;

-- Check A6
SELECT ticket_type, COUNT(DISTINCT case_number) AS cases
FROM tickets GROUP BY 1 ORDER BY cases DESC;

-- Check A1-A4: customer machines with at least one transaction
-- Expected: 6,636
SELECT COUNT(DISTINCT t.external_device_id) AS customer_machines_with_data
FROM device_code_totals t JOIN customer_machines c ON t.external_device_id = c.external_device_id;


/* =====================================================================================
   PART B · WHAT FAILS AND HOW OFTEN        (Figures 2 and 3)
   ===================================================================================== */

-- B1. Failed uses by category (Figure 2a) --------------------------------------------------
-- What: share of all failed uses (any code other than 00) in each category, customer machines.
-- Expected: 7,878,919 failed uses (6.7% of uses); stock-out 41.1%, mechanical 38.8%,
--           user behavior 10.1%, incomplete 6.0%, operational 3.4%, electronics 0.6%, undefined 0.1%.
SELECT COALESCE(b.bucket, 'Invalid value') AS category,
       SUM(t.n) AS failed_uses,
       ROUND(100.0 * SUM(t.n) / SUM(SUM(t.n)) OVER (), 1) AS pct_of_failures
FROM device_code_totals t
JOIN customer_machines c ON t.external_device_id = c.external_device_id
LEFT JOIN fault_codes b ON t.transaction_code = b.transaction_code
WHERE t.transaction_code <> '00'
GROUP BY 1
ORDER BY failed_uses DESC;

-- B2. Overall failure rate -----------------------------------------------------------------
-- What: failed uses as a share of all uses ("about 1 in 15").
SELECT SUM(t.n) AS uses,
       SUM(CASE WHEN t.transaction_code <> '00' THEN t.n ELSE 0 END) AS failed_uses,
       ROUND(100.0 * SUM(CASE WHEN t.transaction_code <> '00' THEN t.n ELSE 0 END) / SUM(t.n), 1) AS pct_failed,
       ROUND(1.0 * SUM(t.n) / SUM(CASE WHEN t.transaction_code <> '00' THEN t.n ELSE 0 END), 1) AS one_in_n
FROM device_code_totals t
JOIN customer_machines c ON t.external_device_id = c.external_device_id;

-- B3. Mechanical faults by kind (Figure 2b) -------------------------------------------------
-- What: each fault kind as a share of ALL failed uses.
-- Expected (customer machines, codes 02 and 11 in the door groups):
--           door blocked or did not open 17.0%, other mechanical 8.7%, door left open 8.4%,
--           door lock fault 4.7% of all failed uses; doors = 78% of mechanical faults.
SELECT b.fault_kind,
       SUM(t.n) AS failed_uses,
       ROUND(100.0 * SUM(t.n) / (SELECT SUM(t2.n) FROM device_code_totals t2
                                 JOIN customer_machines c2 ON t2.external_device_id = c2.external_device_id
                                 WHERE t2.transaction_code <> '00'), 1) AS pct_of_all_failures
FROM device_code_totals t
JOIN customer_machines c ON t.external_device_id = c.external_device_id
JOIN fault_codes b ON t.transaction_code = b.transaction_code
WHERE b.bucket = 'Mechanical'
GROUP BY 1
ORDER BY failed_uses DESC;

-- B4. Families: share of uses and of failures (Figure 2c) -----------------------------------
-- Expected: scrubEx 83.5% of uses / 76.4% of failures; Linen Center 14.4% / 21.4%;
--           scrubBank 1.2% / 0.8%; alEx SD 0.4% / 1.0%.
SELECT c.family,
       COUNT(DISTINCT t.external_device_id) AS machines,
       SUM(t.n) AS uses,
       SUM(CASE WHEN t.transaction_code <> '00' THEN t.n ELSE 0 END) AS failed_uses,
       ROUND(100.0 * SUM(t.n) / SUM(SUM(t.n)) OVER (), 1) AS pct_of_uses,
       ROUND(100.0 * SUM(CASE WHEN t.transaction_code <> '00' THEN t.n ELSE 0 END)
             / SUM(SUM(CASE WHEN t.transaction_code <> '00' THEN t.n ELSE 0 END)) OVER (), 1) AS pct_of_failures
FROM device_code_totals t
JOIN customer_machines c ON t.external_device_id = c.external_device_id
GROUP BY 1
ORDER BY uses DESC;

-- B5. Top five failure codes in each family (Figure 3) ---------------------------------------
-- What: the most frequent failure codes per family, as a share of that family's failed uses.
-- Expected: Linen Center 15 blocked door 67.0% and 26 open-door dispense 21.6% (89% together).
WITH g AS (
  SELECT c.family, t.transaction_code, SUM(t.n) AS n,
         ROUND(100.0 * SUM(t.n) / SUM(SUM(t.n)) OVER (PARTITION BY c.family), 1) AS pct_of_family_failures,
         ROW_NUMBER() OVER (PARTITION BY c.family ORDER BY SUM(t.n) DESC) AS rnk
  FROM device_code_totals t
  JOIN customer_machines c ON t.external_device_id = c.external_device_id
  WHERE t.transaction_code <> '00'
  GROUP BY c.family, t.transaction_code
)
SELECT g.family, g.rnk, g.transaction_code, tc.transaction_description, b.bucket, g.n, g.pct_of_family_failures
FROM g
LEFT JOIN transaction_codes tc ON g.transaction_code = tc.transaction_code
LEFT JOIN fault_codes b ON g.transaction_code = b.transaction_code
WHERE g.rnk <= 5
ORDER BY g.family, g.rnk;


/* =====================================================================================
   PART C · STOCK-OUT RATES BY TYPE        (Figure 4a)
   The report's stock-out figures come from N. Muller's stock-out analysis, which grouped
   machines by product code and was run before the internal-machine exclusion; this query
   reproduces the same measure on customer machines, so values can differ slightly.
   The site hotspot analysis (Figure 4b) is in his analysis and is not repeated here.
   ===================================================================================== */

-- C1. Stock-outs per 1,000 uses, by dispensing type --------------------------------------
-- What: code 03 (item ran out) and code 77 (item not stocked) per 1,000 uses, by type.
--       Linen Centers and return machines record virtually no stock-outs and are left out.
-- Expected (report): about 47 per 1,000 uses overall; 62% code 03, 38% code 77.
SELECT c.mtype AS machine_type,
       COUNT(DISTINCT t.external_device_id) AS machines,
       ROUND(1000.0 * SUM(CASE WHEN t.transaction_code = '03' THEN t.n ELSE 0 END) / SUM(t.n), 1) AS code03_per_1000,
       ROUND(1000.0 * SUM(CASE WHEN t.transaction_code = '77' THEN t.n ELSE 0 END) / SUM(t.n), 1) AS code77_per_1000,
       ROUND(1000.0 * SUM(CASE WHEN t.transaction_code IN ('03','77') THEN t.n ELSE 0 END) / SUM(t.n), 1) AS stockouts_per_1000
FROM device_code_totals t
JOIN customer_machines c ON t.external_device_id = c.external_device_id
WHERE c.family IN ('scrubEx', 'alEx SD', 'scrubBank')
  AND c.mtype NOT IN ('scrubex-3', 'scrubex-7', 'scrubex2.0-3')
GROUP BY c.mtype
ORDER BY stockouts_per_1000 DESC;

-- C2. Stock-outs per 1,000 uses, all dispensing machines together -------------------------
SELECT COUNT(DISTINCT t.external_device_id) AS machines,
       SUM(t.n) AS uses,
       ROUND(1000.0 * SUM(CASE WHEN t.transaction_code IN ('03','77') THEN t.n ELSE 0 END) / SUM(t.n), 1) AS stockouts_per_1000,
       ROUND(100.0 * SUM(CASE WHEN t.transaction_code = '03' THEN t.n ELSE 0 END)
             / SUM(CASE WHEN t.transaction_code IN ('03','77') THEN t.n ELSE 0 END), 1) AS pct_code03
FROM device_code_totals t
JOIN customer_machines c ON t.external_device_id = c.external_device_id
WHERE c.family IN ('scrubEx', 'alEx SD', 'scrubBank')
  AND c.mtype NOT IN ('scrubex-3', 'scrubex-7', 'scrubex2.0-3');


/* =====================================================================================
   PART D · RANKING MACHINES WITHIN EACH TYPE   (creates table machine_rankings)
   ===================================================================================== */

-- D1. machine_rankings: one row per ranked machine ---------------------------------------
-- What: the table Notebook 02 reads. Same columns and logic as the table built for the
--       October deliverables (per-type rankings shared with IPA): customer machines with at
--       least 1,000 uses, in types with at least 20 such machines, ranked within type by fault
--       rate (rank_in_type 1 = highest) and split into tenths (decile 1 = worst 10%), with
--       location, faults by kind (updated grouping, see A3), stock-outs, activity and tickets.
-- Expected: 5,993 ranked machines (5,377 in the 15 report types; mlc-1 = 417).
-- Note: tenths are formed with NTILE(10); machines tied exactly at a decile boundary may fall
--       on either side.
DROP TABLE IF EXISTS machine_rankings;
CREATE TABLE machine_rankings AS
WITH dev AS (
  SELECT d.external_device_id,
         COALESCE(LOWER(TRIM(d.machine_type)), '(blank)') AS machine_type,
         SUM(t.n) AS txns,
         SUM(CASE WHEN f.bucket IN ('Mechanical', 'Electronics') THEN t.n ELSE 0 END) AS machine_faults,
         SUM(CASE WHEN f.fault_kind = 'door_blocked'     THEN t.n ELSE 0 END) AS door_blocked,
         SUM(CASE WHEN f.fault_kind = 'door_left_open'   THEN t.n ELSE 0 END) AS door_left_open,
         SUM(CASE WHEN f.fault_kind = 'door_not_locked'  THEN t.n ELSE 0 END) AS door_not_locked,
         SUM(CASE WHEN f.fault_kind = 'other_mechanical' THEN t.n ELSE 0 END) AS other_mechanical,
         SUM(CASE WHEN f.fault_kind = 'electronics'      THEN t.n ELSE 0 END) AS electronics,
         SUM(CASE WHEN f.bucket = 'Stock-out'            THEN t.n ELSE 0 END) AS stock_outs
  FROM device_code_totals t
  JOIN devices_excl_internal d ON t.external_device_id = d.external_device_id
  LEFT JOIN fault_codes f ON TRIM(t.transaction_code) = f.transaction_code
  GROUP BY 1, 2
  HAVING SUM(t.n) >= 1000
),
ranked AS (
  SELECT *,
         NTILE(10) OVER (PARTITION BY machine_type ORDER BY 1.0 * machine_faults / txns DESC) AS decile,
         RANK()    OVER (PARTITION BY machine_type ORDER BY 1.0 * machine_faults / txns DESC) AS rank_in_type,
         COUNT(*)  OVER (PARTITION BY machine_type) AS ranked_in_type
  FROM dev
),
dy AS (
  SELECT external_device_id, SUM(active_days) AS active_days,
         MIN(first_day) AS first_active, MAX(last_day) AS last_active
  FROM device_half_faults
  GROUP BY 1
),
tx AS (
  SELECT TRIM("Serial #") AS external_device_id, COUNT(*) AS tickets
  FROM SalesForce
  GROUP BY 1
)
SELECT r.machine_type,
       CASE
         WHEN r.machine_type LIKE 'mlc%' OR r.machine_type LIKE 'alex2.0%' THEN 'alEx Linen Center'
         WHEN r.machine_type LIKE 'sbsx%' THEN 'scrubBank'
         WHEN r.machine_type LIKE 'sd%' OR r.machine_type LIKE '%alexsd%' THEN 'alEx SD'
         WHEN r.machine_type LIKE 'scrubex%' THEN 'scrubEx'
         ELSE 'Unknown'
       END AS family,
       r.rank_in_type, r.ranked_in_type, r.decile,
       CASE WHEN r.decile = 1 THEN 'worst 10%' ELSE 'other 90%' END AS group_label,
       r.external_device_id,
       d.location_name, d.city, d.state, d.clearview_url AS customer_host,
       d.device_status, d.cpu_firmware,
       r.txns, r.machine_faults,
       ROUND(1000.0 * r.machine_faults / r.txns, 1) AS faults_per_1000,
       r.door_blocked, r.door_left_open, r.door_not_locked, r.other_mechanical, r.electronics,
       r.stock_outs,
       dy.active_days, dy.first_active, dy.last_active,
       COALESCE(tx.tickets, 0) AS tickets
FROM ranked r
JOIN devices_excl_internal d ON r.external_device_id = d.external_device_id
LEFT JOIN dy ON r.external_device_id = dy.external_device_id
LEFT JOIN tx ON r.external_device_id = tx.external_device_id
WHERE r.ranked_in_type >= 20;

-- Check D1
SELECT COUNT(*) AS ranked_machines,
       SUM(CASE WHEN group_label = 'worst 10%' THEN 1 ELSE 0 END) AS worst_10pct_machines,
       SUM(CASE WHEN machine_type = 'mlc-1' THEN 1 ELSE 0 END) AS mlc1_machines
FROM machine_rankings;

-- The 15 machine types shown in the report
DROP VIEW IF EXISTS report_types;
CREATE VIEW report_types AS
SELECT 'mlc-1' AS machine_type UNION ALL SELECT 'alex2.0-3' UNION ALL SELECT 'alex2.0-1' UNION ALL SELECT 'alex2.0-4'
UNION ALL SELECT 'sd-49' UNION ALL SELECT 'scrubex-1' UNION ALL SELECT 'scrubex-2' UNION ALL SELECT 'scrubex2.0-5'
UNION ALL SELECT 'scrubex2.0-2' UNION ALL SELECT 'scrubex2.0-4' UNION ALL SELECT 'scrubex-5' UNION ALL SELECT 'scrubex-4'
UNION ALL SELECT 'scrubex2.0-3' UNION ALL SELECT 'sbsx-51' UNION ALL SELECT 'sbsx-49';


/* =====================================================================================
   PART E · WHERE MACHINE FAULTS CONCENTRATE     (Figures 5 and 6)
   ===================================================================================== */

-- E1. Worst 10% results table (Figure 5) ---------------------------------------------------
-- What: for each report type: machines ranked, fault rate ("1 in N uses") for the whole type,
--       the worst 10% and the other 90% (pooled: total faults / total uses), the worst 10%'s
--       share of the type's faults, and how many times more often the worst fault.
-- Expected: e.g. mlc-1 1 in 5 / 3 in 4 / 1 in 6, share 30%; scrubex-1 share 59%, ratio 12.1.
WITH g AS (
  SELECT m.machine_type,
         COUNT(*) AS ranked,
         SUM(m.machine_faults) AS faults, SUM(m.txns) AS uses,
         SUM(CASE WHEN m.group_label = 'worst 10%' THEN m.machine_faults END) AS w_faults,
         SUM(CASE WHEN m.group_label = 'worst 10%' THEN m.txns END)           AS w_uses,
         SUM(CASE WHEN m.group_label = 'other 90%' THEN m.machine_faults END) AS o_faults,
         SUM(CASE WHEN m.group_label = 'other 90%' THEN m.txns END)           AS o_uses
  FROM machine_rankings m JOIN report_types r ON m.machine_type = r.machine_type
  GROUP BY m.machine_type
)
SELECT machine_type, ranked,
       ROUND(1.0 * uses / faults, 0)       AS whole_type_1_in_n,
       ROUND(1.0 * w_uses / w_faults, 1)   AS worst10_1_in_n,
       ROUND(1.0 * o_uses / o_faults, 0)   AS other90_1_in_n,
       ROUND(100.0 * w_faults / faults, 0) AS pct_faults_from_worst10,
       ROUND((1.0 * w_faults / w_uses) / (1.0 * o_faults / o_uses), 1) AS fault_ratio_worst_vs_other
FROM g
ORDER BY pct_faults_from_worst10 DESC;

-- E2. All customer machines per report type (the "All machines" column) ----------------------
SELECT c.mtype AS machine_type, COUNT(DISTINCT c.external_device_id) AS customer_machines_with_data
FROM customer_machines c
JOIN (SELECT DISTINCT external_device_id FROM device_code_totals) a ON c.external_device_id = a.external_device_id
JOIN report_types r ON c.mtype = r.machine_type
GROUP BY 1 ORDER BY 2 DESC;

-- E3. Fault kinds, worst 10% vs other 90% (Figure 6) -----------------------------------------
-- What: share of each group's machine faults that are of each kind.
-- Expected: e.g. mlc-1 door blocked 72% (worst) vs 57% (other); sbsx-51 door not locked 85% vs 28%.
SELECT m.machine_type, m.group_label,
       ROUND(100.0 * SUM(m.door_blocked)     / SUM(m.machine_faults), 1) AS pct_door_blocked,
       ROUND(100.0 * SUM(m.door_left_open)   / SUM(m.machine_faults), 1) AS pct_door_left_open,
       ROUND(100.0 * SUM(m.door_not_locked)  / SUM(m.machine_faults), 1) AS pct_door_not_locked,
       ROUND(100.0 * SUM(m.other_mechanical) / SUM(m.machine_faults), 1) AS pct_other_mechanical,
       ROUND(100.0 * SUM(m.electronics)      / SUM(m.machine_faults), 1) AS pct_electronics
FROM machine_rankings m JOIN report_types r ON m.machine_type = r.machine_type
GROUP BY 1, 2
ORDER BY 1, 2 DESC;


/* =====================================================================================
   PART F · PERSISTENCE ACROSS THE TWO HALVES OF THE YEAR     (Figure 7a)
   ===================================================================================== */

-- F1. Share of the first half's worst 10% still worst in the second half --------------------
-- What: machines with at least 500 uses in EACH half are ranked within type in each half
--       separately; persistence = overlap of the two worst-10% groups (10% expected by chance).
-- Expected: mlc-1 67.5%, alex2.0-3 65.0%, scrubex-2 59.2%, ..., scrubex2.0-5 25.0%.
WITH h AS (
  SELECT f.external_device_id, f.half, f.txns, f.machine_faults, m.machine_type
  FROM device_half_faults f
  JOIN machine_rankings m ON f.external_device_id = m.external_device_id
  JOIN report_types r ON m.machine_type = r.machine_type
),
both_halves AS (
  SELECT external_device_id FROM h WHERE txns >= 500 GROUP BY 1 HAVING COUNT(*) = 2
),
ranked AS (
  SELECT h.*, NTILE(10) OVER (PARTITION BY h.machine_type, h.half
                              ORDER BY 1.0 * h.machine_faults / h.txns DESC) AS decile
  FROM h JOIN both_halves b ON h.external_device_id = b.external_device_id
),
w AS (
  SELECT external_device_id, machine_type,
         MAX(CASE WHEN half = 1 AND decile = 1 THEN 1 ELSE 0 END) AS worst_h1,
         MAX(CASE WHEN half = 2 AND decile = 1 THEN 1 ELSE 0 END) AS worst_h2
  FROM ranked GROUP BY 1, 2
)
SELECT machine_type,
       COUNT(*) AS machines,
       SUM(worst_h1) AS worst_in_first_half,
       ROUND(100.0 * SUM(CASE WHEN worst_h1 = 1 AND worst_h2 = 1 THEN 1 ELSE 0 END) / SUM(worst_h1), 1) AS pct_still_worst
FROM w
GROUP BY 1
HAVING SUM(worst_h1) >= 5
ORDER BY pct_still_worst DESC;


/* =====================================================================================
   PART G · SERVICE GAP AND NEVER-TICKETED MACHINES     (Figures 7b and 8)
   Tickets here are tickets of any kind.
   ===================================================================================== */

-- G1. Faults and tickets, worst 10% vs other 90% (Figure 8) ----------------------------------
-- What: Faults (x) = worst 10%'s fault rate / other 90%'s; Tickets (x) = worst 10%'s tickets
--       per machine / other 90%'s; share of machines with no ticket in each group.
-- Expected: faults 4-12x but tickets 1.2-2.5x (sd-49 0.7x); e.g. scrubex2.0-3 no ticket 10% vs 52%.
WITH g AS (
  SELECT m.machine_type, m.group_label,
         COUNT(*) AS machines,
         1.0 * SUM(m.machine_faults) / SUM(m.txns) AS fault_rate,
         1.0 * SUM(m.tickets) / COUNT(*) AS tickets_per_machine,
         100.0 * SUM(CASE WHEN m.tickets = 0 THEN 1 ELSE 0 END) / COUNT(*) AS pct_no_ticket
  FROM machine_rankings m JOIN report_types r ON m.machine_type = r.machine_type
  GROUP BY 1, 2
)
SELECT w.machine_type, w.machines AS worst10_machines,
       ROUND(w.fault_rate / o.fault_rate, 1) AS faults_x,
       ROUND(w.tickets_per_machine / o.tickets_per_machine, 1) AS tickets_x,
       ROUND(w.pct_no_ticket, 0) AS pct_no_ticket_worst,
       ROUND(o.pct_no_ticket, 0) AS pct_no_ticket_other
FROM g w JOIN g o ON w.machine_type = o.machine_type
WHERE w.group_label = 'worst 10%' AND o.group_label = 'other 90%' AND w.machines >= 5
ORDER BY faults_x DESC;

-- G2. Worst-10% machines with no ticket all year ---------------------------------------------
-- Expected: 545 worst-10% machines in the 15 types; about 30% with no ticket.
SELECT COUNT(*) AS worst10_machines,
       ROUND(100.0 * SUM(CASE WHEN m.tickets = 0 THEN 1 ELSE 0 END) / COUNT(*), 0) AS pct_no_ticket
FROM machine_rankings m JOIN report_types r ON m.machine_type = r.machine_type
WHERE m.group_label = 'worst 10%';

-- G3. Never-ticketed machines and their share of machine faults (Figure 7b) -----------------
-- Expected: 53% of ranked machines never ticketed; they carry 37% of machine faults (~1.1M),
--           including 401,101 faults on worst-10% machines.
SELECT ROUND(100.0 * SUM(CASE WHEN m.tickets = 0 THEN 1 ELSE 0 END) / COUNT(*), 0) AS pct_machines_never_ticketed,
       ROUND(100.0 * SUM(CASE WHEN m.tickets = 0 THEN m.machine_faults ELSE 0 END) / SUM(m.machine_faults), 0) AS pct_faults_on_them,
       SUM(CASE WHEN m.tickets = 0 THEN m.machine_faults ELSE 0 END) AS faults_on_never_ticketed,
       SUM(CASE WHEN m.tickets = 0 AND m.group_label = 'worst 10%' THEN m.machine_faults ELSE 0 END) AS faults_on_worst10_never_ticketed
FROM machine_rankings m JOIN report_types r ON m.machine_type = r.machine_type;


/* =====================================================================================
   PART H · REPEAT TICKETS     (Figure 10)
   Unplanned tickets only, on ranked machines.
   ===================================================================================== */

-- H1. Another unplanned ticket within 30 / 60 days of closing ------------------------------
-- What: for each closed unplanned ticket, whether the same machine's next unplanned ticket
--       opens within 30 (or 60) days after it closed; by family and worst 10% / other 90%.
-- Expected: overall 23% within 30 days, 31% within 60; Linen Center worst 37% vs other 23%;
--           scrubEx worst 32% vs other 20% (30 days).
WITH u AS (
  SELECT DISTINCT t.case_number, t.external_device_id, t.opened, t.closed
  FROM tickets t
  JOIN machine_rankings m ON t.external_device_id = m.external_device_id
  JOIN report_types r ON m.machine_type = r.machine_type
  WHERE t.ticket_type = 'unplanned' AND t.opened IS NOT NULL
),
seq AS (
  SELECT u.*, LEAD(u.opened) OVER (PARTITION BY u.external_device_id ORDER BY u.opened, u.case_number) AS next_opened
  FROM u
),
gaps AS (
  SELECT s.external_device_id,
         julianday(SUBSTR(s.next_opened, 1, 10)) - julianday(SUBSTR(s.closed, 1, 10)) AS gap_days
  FROM seq s
  WHERE s.closed IS NOT NULL
)
SELECT m.family, m.group_label,
       COUNT(*) AS closed_tickets,
       ROUND(100.0 * AVG(CASE WHEN g.gap_days BETWEEN 0 AND 30 THEN 1.0 ELSE 0 END), 0) AS pct_repeat_30_days,
       ROUND(100.0 * AVG(CASE WHEN g.gap_days BETWEEN 0 AND 60 THEN 1.0 ELSE 0 END), 0) AS pct_repeat_60_days
FROM gaps g
JOIN machine_rankings m ON g.external_device_id = m.external_device_id
GROUP BY 1, 2
ORDER BY 1, 2 DESC;


/* =====================================================================================
   PART I · DAILY TABLE FOR THE REPAIR ANALYSIS     (Figure 9; computed in Notebook 02)
   The fault rate in the 30 days before and after each unplanned ticket needs a machine-by-day
   table; Notebook 02 builds it (with DuckDB if installed) and runs the before/after comparison.
   This is the same query, for reference or to build it here instead.
   ===================================================================================== */

-- I1. [SLOW] Uses and machine faults per machine per day -------------------------------------
CREATE TABLE IF NOT EXISTS device_day_faults AS
SELECT t.external_device_id,
       SUBSTR(t.transaction_date_local, 1, 10) AS day,
       COUNT(*) AS txns,
       SUM(CASE WHEN b.bucket IN ('Mechanical', 'Electronics') THEN 1 ELSE 0 END) AS faults
FROM transaction_events t
LEFT JOIN fault_codes b ON TRIM(t.transaction_code) = b.transaction_code
GROUP BY 1, 2;

/* ============================== END OF NOTEBOOK 01 ================================== */
