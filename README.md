# Same medicine, how much more? Branded vs Jan Aushadhi prices

Many people pay for a brand name when the same salt and strength is sold much cheaper under the government's Jan Aushadhi scheme. I wanted to see how big that difference really is. I used MySQL 8.0, a Kaggle dataset of Indian medicines (about 254,000 rows) and the Jan Aushadhi price list.

## What I found

I could compare 100,513 branded tablets and capsules with a Jan Aushadhi price.

- The typical brand costs about **3.4 times** the Jan Aushadhi price per tablet. (I used the median, because a few very high prices pull the average up to 4.05.)
- **85%** of brands cost at least 2 times more, **24%** at least 5 times more, and **2.5%** at least 10 times more.
- Some salts are much worse than others. Temozolomide 250mg and sildenafil 20mg have a typical markup of about 29 times.
- For eight common medicines (blood pressure, cholesterol, diabetes, blood thinner), taking one tablet a day, switching from a typical brand to Jan Aushadhi saves about **₹12,566 a year**. Rosuvastatin saves the most (₹3,509) and metformin the least (₹372).
- Among manufacturers with at least 50 brands, up to **71%** of their brands fall in the most marked-up quarter of the market (Aprica Pharmaceuticals). An average manufacturer would be at 25%.
- The cheapest and dearest brand of one medicine can look hundreds of times apart, but that came from a few odd prices in the data. Ignoring the cheapest and dearest 10% of brands, the widest gap is about 25 times.

![How much more a brand costs than Jan Aushadhi](outputs/chart_markup_bands.png)

![Yearly cost of 8 common medicines, brand vs Jan Aushadhi](outputs/chart_yearly_savings.png)

Full results are in [`outputs/`](outputs/): [overall markup](outputs/q1a_markup_summary.csv) and [median](outputs/q1b_median_markup.csv), [top 20 salts by markup](outputs/q2_top_markup_salts.csv), [yearly savings per medicine](outputs/q3_annual_savings.csv), [manufacturer tiers](outputs/q4_manufacturer_tiers.csv) and [price spread per salt](outputs/q5_price_spread.csv). This is a price comparison, not medical advice.

## How I did it

1. Loaded both files into MySQL and checked the data quality (`sql/01`, `sql/02`).
2. Cleaned both tables and built a matching key (`salt_key`) from the salt names and strength, using regular expressions (`sql/03`).
3. Joined the tables on that key and answered five questions with CTEs, window functions and `GROUP BY` (`sql/04`).

Getting the key right took most of the time. The share of brands I could match went from **47.5% to 65.3%** as I fixed things like brackets, "hydrochloride" and "sodium" in names, and a regex escaping mistake of my own. The brands that were left mostly have no Jan Aushadhi equivalent, so I stopped there.

## Choices I made

- Only plain tablets and capsules, no discontinued brands, and no SR, dispersible or chewable forms (not a fair comparison).
- Price per tablet or capsule on both sides, and the median instead of the average for the headline numbers.
- For the savings, one tablet a day for 365 days, using the median brand price.

## Things to keep in mind

- The results cover the **65% of brands that have a Jan Aushadhi match**, not the whole market.
- Some prices in the source data look wrong. Medians and percentiles reduce the effect but don't remove it.
- About 400 rows of the Jan Aushadhi PDF were lost when I converted it to CSV (wrapped names, mostly consumables).
- The savings basket is just an example, and a high manufacturer percentage doesn't prove overcharging.

## Files

- `sql/` the scripts in order, plus a `scratch/` folder for experiments
- `outputs/` the result files (Q1 to Q5) and the charts
- `learning_notes/` notes I made while learning SQL
- `data/` the raw files (not in the repo)

To run it, put the Kaggle "A-Z Medicines Dataset of India" and the Jan Aushadhi price list in `data/`, then run `sql/01` to `sql/04` in MySQL 8.0.
