# Same Medicine, How Much More? Branded vs Jan Aushadhi Prices

![Summary](outputs/hero_summary.png)

---

## What is this?

A MySQL analysis that compares **100,513 branded tablets and capsules** in India with the price of the **same salt and strength** in the government's Jan Aushadhi generic scheme.

It answers five questions: how much more brands cost, which salts and manufacturers are the most marked up, how much a patient saves in a year, and how widely brands of one medicine differ in price.

---

## What problem it solves

The two price lists name the same medicine differently, so they can't be compared directly:

| Source | How telmisartan 40mg appears |
|---|---|
| Jan Aushadhi | `Telmisartan Tablets IP 40mg` |
| Branded (Kaggle) | `Telmisartan (40mg)` |

This project:

1. Cleans both sources into one matching key (`salt_key`), here `telmisartan 40mg`, which matches 936 brands to its Jan Aushadhi price.
2. Joins them into one comparison table, `price_comparison`.
3. Answers each question with a documented query in `sql/04_analysis_queries.sql`.

---

## Key findings

* The typical (median) brand costs **3.44×** its Jan Aushadhi equivalent per unit: 85% of brands cost at least 2× more, 24% at least 5×, 2.5% at least 10×.
* **Eight common chronic medicines would cost ₹12,566 a year less** on Jan Aushadhi (one tablet a day, typical = median brand; prices for one salt vary a lot between brands, so a cheaper brand saves less).
* Among manufacturers with 50+ brands, up to **71%** of their brands sit in the most marked-up quarter of the market (baseline 25%).

![Markup distribution](outputs/chart_markup_distribution.png)

---

## Repo structure and roles

| File / folder | Purpose |
|---|---|
| `sql/01_schema_and_load.sql` | Create tables and load the raw files |
| `sql/02_data_quality_audit.sql` | Checks on the raw data |
| `sql/03_clean_and_normalize.sql` | Build `clean_branded`, `clean_jan_aushadhi` and `salt_key` |
| `sql/04_analysis_queries.sql` | `price_comparison`, match rate, Q1 to Q5 |
| `sql/scratch/` | Experiments |
| `outputs/` | Result CSVs (Q1 to Q5) and charts |
| `learning_notes/` | Notes I made while learning SQL |

---

## Pipeline

```
raw_branded_medicines (253,973) ──► clean_branded (153,852) ──┐
                                                               ├─ INNER JOIN on salt_key ─► price_comparison (100,513) ─► Q1-Q5
raw_jan_aushadhi (2,031) ────────► clean_jan_aushadhi (946) ───┘
```

* **Scope:** plain tablets and capsules, no discontinued brands, no SR / dispersible / chewable forms.
* **Matching key:** lower-case, remove brackets and salt-form words (hydrochloride, sodium...), tidy strengths ("100 mg" to "100mg"), sort multi-salt names A-Z so "A + B" equals "B + A".
* **Match rate:** improved from 47.5% to **65.3%** by fixing salt-form words, brackets and a regex escaping bug. The rest mostly has no Jan Aushadhi equivalent.


Two patterns from `sql/03` and `sql/04` that carry most of the work:

```sql
-- same key for "A + B" and "B + A"; strip salt-form words but keep "sodium chloride"
REGEXP_REPLACE(c1, '\\b((di|mono)?hydrochloride|sodium|potassium)\\b(?! chloride)', '')
CASE WHEN c2 = '' THEN c1
     ELSE CONCAT(LEAST(c1, c2), ' + ', GREATEST(c1, c2)) END AS salt_key

-- median in MySQL (no MEDIAN()): average the middle row(s)
WHERE rn IN (FLOOR((total + 1) / 2), CEIL((total + 1) / 2))
```

---

## Questions answered and SQL used

| # | Question | Technique |
|---|---|---|
| Q1 | How much more do brands cost overall? | `SUM(CASE WHEN ...)`, median with `ROW_NUMBER` + `COUNT OVER` |
| Q2 | Which salts have the highest typical markup? | `PARTITION BY`, `HAVING`, top 3 brands per salt |
| Q3 | What does a patient save in a year? | chained CTEs, median, `SUM` |
| Q4 | Which manufacturers are most marked up? | `NTILE(4)`, `GROUP BY` |
| Q5 | How widely do brand prices differ? | `NTILE(10) OVER (PARTITION BY ...)`, percentiles |

Result files: [Q1a](outputs/q1a_markup_summary.csv), [Q1b](outputs/q1b_median_markup.csv), [Q2](outputs/q2_top_markup_salts.csv), [Q3](outputs/q3_annual_savings.csv), [Q4](outputs/q4_manufacturer_tiers.csv), [Q5](outputs/q5_price_spread.csv).

---

## How I checked the results

* Row counts after each build, and `COUNT(*)` vs `COUNT(DISTINCT id)` after joins to catch duplicate rows.
* Looked at the extreme rows by hand: a 672x spread for cefuroxime was two bad source prices, which is why Q5 uses percentiles instead of min/max.
* Re-ran the headline queries on the final tables and compared them with the numbers above.

---

## Limitations

* Covers the 65% of brands that have a Jan Aushadhi match, not the whole market.
* Some source prices look wrong; medians and percentiles reduce the effect.
* About 400 rows of the Jan Aushadhi PDF were lost in conversion.
* The savings basket is an example. A high manufacturer percentage doesn't prove overcharging.
* This is a price comparison, not medical advice.

---

## Data sources

* Kaggle: *A-Z Medicines Dataset of India* (not in the repo).
* Jan Aushadhi product price list (PDF, converted to CSV by me; not in the repo).
