# Same medicine, how much more? Branded vs Jan Aushadhi prices (MySQL)

Many people pay for a brand name when the same salt and strength is sold much cheaper under the government's Jan Aushadhi scheme. This project measures that gap. I cleaned two messy sources in MySQL 8.0, built a matching key to join them, and answered five questions with CTEs and window functions.

**Result:** across 100,513 matched brands, the typical (median) brand costs **3.44×** its Jan Aushadhi equivalent per tablet or capsule, and eight common chronic medicines would cost about **₹12,566 a year less** on Jan Aushadhi.

## Findings

- **Markup:** median 3.44×, average 4.05×, maximum 242×. The average is pulled up by a long right tail, so I report the median.
- **Distribution:** 85.15% of brands cost at least 2× more, 24.04% at least 5×, and 2.54% at least 10×.
- **By salt (Q2):** the highest typical markups are temozolomide 250mg (29.9×), sildenafil 20mg (29.0×) and glimepiride 0.5mg (18.5×).
- **Yearly saving (Q3):** ₹12,565.74 for eight chronic medicines, one unit a day, typical brand vs Jan Aushadhi. Rosuvastatin 10mg saves the most (₹3,509), metformin 500mg the least (₹372).
- **By manufacturer (Q4):** among manufacturers with 50+ brands, up to 71% of their brands fall in the most marked-up quarter of the market (Aprica Pharmaceuticals 71%, Eris Lifesciences 60%). Baseline is 25%.
- **Spread within a salt (Q5):** on the 10th to 90th percentile, the widest gap between brands of the same medicine is about 25× (salbutamol 4mg). Plain min/max gave up to 672× because of a few bad source prices.

![Share of matched brands by markup band](outputs/chart_markup_bands.png)

![Yearly cost of 8 common medicines, brand vs Jan Aushadhi](outputs/chart_yearly_savings.png)

Result files: [Q1a](outputs/q1a_markup_summary.csv), [Q1b](outputs/q1b_median_markup.csv), [Q2](outputs/q2_top_markup_salts.csv), [Q3](outputs/q3_annual_savings.csv), [Q4](outputs/q4_manufacturer_tiers.csv), [Q5](outputs/q5_price_spread.csv). This is a price comparison, not medical advice.

## Data and pipeline

| Source | Raw rows | After cleaning |
|---|---:|---:|
| Kaggle "A-Z Medicines Dataset of India" (branded) | 253,973 | 153,852 (`clean_branded`) |
| Jan Aushadhi price list (PDF converted to CSV) | 2,031 | 946 (`clean_jan_aushadhi`, 939 distinct salt keys) |

```
raw_branded_medicines ──► clean_branded ──┐
                                          ├─ INNER JOIN on salt_key ─► price_comparison (100,513 rows) ─► Q1 to Q5
raw_jan_aushadhi ───────► clean_jan_aushadhi ─┘   (Jan collapsed to 1 row per salt with AVG)
```

`price_comparison` columns: `id, name, manufacturer_name, salt_key, brand_ppu, jan_avg_ppu, markup`, where `markup = brand_ppu / jan_avg_ppu` and `ppu` is price per unit.

**Scope filters.** Branded: not discontinued, pack label contains tablet or capsule, SR and DT variants excluded, price above 0. Jan: tablet or capsule, price above 0, release variants excluded (sustained, prolonged, extended, modified, delayed, dispersible, chewable, soluble, effervescent, sublingual). Gastro-resistant tablets are kept.

## The matching key

The two sources name the same medicine differently, so the join needs a normalised `salt_key` (for example `amlodipine 5mg + telmisartan 40mg`). It is built in a chain of CTEs, one cleaning step at a time, so each step can be run and checked on its own:

1. Lower-case, `clavulanic acid` → `clavulanate`, strip brackets.
2. Remove form words with a regex: tablet, capsule, IP, BP, USP and salt-form words (`(di|mono)?hydrochloride`, sodium, potassium, axetil, proxetil).
3. Keep `sodium chloride` and `potassium chloride` with a negative lookahead: `\\b(...)\\b(?! chloride)`.
4. Collapse spaces, and turn `100 mg` into `100mg` so strengths match.
5. Turn ` and ` and commas into ` + `, count salts by counting separators, and split into two salts.
6. Sort the two salts with `LEAST` / `GREATEST` so `A + B` and `B + A` give the same key. Jan rows with three or more salts get a NULL key and are dropped.

Unit price is `price / pack_qty`, where `pack_qty` is the first integer in the pack label (`REGEXP_SUBSTR`), on both sides.

Things that cost me matches and are worth knowing:

- MySQL string escaping needs doubled backslashes (`'\\s+'`, `'\\b'`). A single `\s` silently becomes the letter `s` (it turned "nimesulide" into "nime ulide"), and a single `\b` matches nothing. Checking for double spaces and leftover words caught both.
- `CREATE TABLE ... AS` made `salt_key` a TEXT column, so the index needs a prefix length: `CREATE INDEX ... (salt_key(100))`.

**Match rate** (matched brands out of 153,852), step by step:

| Step | Matched | Rate |
|---|---:|---:|
| First version (salt + strength + dosage form) | 73,096 | 47.5% |
| Removed zero-price Jan rows, allowed gastro-resistant | 77,891 | 50.6% |
| Stripped brackets | 78,035 | 50.7% |
| Stripped salt-form words | 92,706 | 60.3% |
| Chloride lookahead, clavulanate, whitespace fix | 95,126 | 61.8% |
| Fixed regex escaping in the branded chain | 97,594 | 63.4% |
| Joined on `salt_key` only (tablet and capsule treated as the same) | **100,513** | **65.33%** |

I used anti-joins (`LEFT JOIN ... WHERE j.salt_key IS NULL`) to list the most common unmatched salts. What was left was mostly real gaps, such as strengths, release types or combinations that Jan Aushadhi does not sell, so I stopped cleaning there.

## SQL techniques used

| Question | Technique |
|---|---|
| Build | `CREATE TABLE ... AS WITH ...`, regex functions, `LEAST`/`GREATEST`, prefix indexes |
| Join | INNER JOIN, anti-join, collapsing the "one" side with `GROUP BY` + `AVG` first. Joining raw Jan rows gave 75,572 rows against 73,096 distinct brands, from duplicate Jan keys. |
| Q1 | `SUM(CASE WHEN ... )` for percentages, and a median with `ROW_NUMBER()` and `COUNT(*) OVER ()` (MySQL has no `MEDIAN()`): average the rows at `FLOOR((n+1)/2)` and `CEIL((n+1)/2)` |
| Q2 | median markup per salt with `PARTITION BY`, `HAVING` for at least 5 brands, top 3 brands per salt with `ROW_NUMBER` |
| Q3 | chained CTEs: median brand price per unit, times 365, minus Jan price times 365, then `SUM` |
| Q4 | `NTILE(4)` over all markups, then the share of each manufacturer's brands in tier 4 |
| Q5 | `NTILE(10) OVER (PARTITION BY salt_key ORDER BY brand_ppu)`, and `p90 / p10` with `MAX(CASE WHEN decile = n ...)` |

## How I checked the results

- Row counts after every build, and `COUNT(*)` against `COUNT(DISTINCT id)` after each join, to catch duplicated rows.
- Looked at the extreme rows by hand. For cefuroxime 500mg (672× min to max), the cheapest row was a pack of 4 for ₹1.25 and the dearest a pack of 10 for ₹2,100, so the extremes were source errors, not real prices. That is why Q5 uses percentiles.
- Showed that suspicious prices were not a `pack_qty` parsing bug, by looking at the label and price of the rows involved.
- Re-ran the headline queries on the final tables and compared them with the numbers above.

## Limitations

- Results cover the **65% of brands that have a Jan Aushadhi match**, not the whole market.
- Some source prices look wrong (for example a pack of 10 listed at ₹2,100). Medians and percentiles reduce the effect but do not remove it.
- A few brands appear twice with small differences (Cialis, Zoryl 0.5), which can slightly affect brand counts and the top-3 lists.
- About 400 rows of the Jan Aushadhi PDF were lost in conversion (wrapped names, mostly consumables). I also excluded Jan rows with a zero price or three or more salts, and 37 of the 946 remaining Jan rows have no usable pack size, so they have no unit price and do not feed into the Jan averages.
- Salt forms (hydrochloride, sodium and similar) are treated as the same drug, and tablet and capsule are treated as equivalent when salt and strength match.
- Where a salt has more than one Jan row, their average is used (7 salts).
- The savings basket is illustrative: one unit a day, typical brand, glimepiride counted once at 2mg, metformin SR excluded.
- A high manufacturer percentage reflects which salts a company sells as well as its pricing, so it is not a ranking of who overcharges.

## Repo

```
sql/
  01_schema_and_load.sql        tables and raw load
  02_data_quality_audit.sql     checks on the raw data
  03_clean_and_normalize.sql    clean_branded, clean_jan_aushadhi, salt_key, indexes
  04_analysis_queries.sql       price_comparison, match rate, Q1 to Q5
  scratch/                      experiments
outputs/                        result CSVs and charts
learning_notes/                 notes I made while learning SQL
data/                           raw files (not in the repo)
```

To reproduce: put the Kaggle "A-Z Medicines Dataset of India" and the Jan Aushadhi price list in `data/`, then run `sql/01` to `sql/04` in order on MySQL 8.0.
