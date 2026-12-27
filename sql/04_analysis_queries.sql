-- price_comparison
-- (run 03_clean_and_normalize.sql first- because this file needs clean_jan_aushadhi and clean_branded)

USE india_medicine_pricing;
DROP TABLE IF EXISTS price_comparison;

CREATE TABLE price_comparison AS
WITH jan_avg AS (
    SELECT salt_key,
           ROUND(AVG(price_per_unit), 4) AS jan_avg_ppu
    FROM clean_jan_aushadhi
    GROUP BY salt_key
)
SELECT b.id,
       b.name,
       b.manufacturer_name,
       b.salt_key,
       b.price_per_unit AS brand_ppu,
       j.jan_avg_ppu,
       ROUND(b.price_per_unit / j.jan_avg_ppu, 2) AS markup
FROM clean_branded AS b
INNER JOIN jan_avg AS j ON b.salt_key = j.salt_key;

-- MATCH RATE: what share of in-scope brands could be compared with a Jan Aushadhi price?

SELECT m.matched_brands,
       t.total_brands,
       ROUND(100 * m.matched_brands / t.total_brands, 2) AS match_pct
FROM (SELECT COUNT(*) AS matched_brands FROM price_comparison) AS m
CROSS JOIN (SELECT COUNT(*) AS total_brands FROM clean_branded) AS t;

-- Q1: Markup summary
-- Q1a: how much more do branded medicines cost than the Aushadhi equivalent, overall?

SELECT COUNT(*)               AS matched_brands,
       ROUND(AVG(markup), 2)  AS avg_markup,
       MAX(markup)            AS max_markup,
       ROUND( 100 * SUM(CASE WHEN markup >= 2 THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_2x,
       ROUND( 100 * SUM(CASE WHEN markup >= 5 THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_5x,
       ROUND( 100 * SUM(CASE WHEN markup >= 10 THEN 1 ELSE 0 END)/COUNT(*),2) AS pct_10x
FROM price_comparison;

-- Q1b: median markup (the typical brand)

WITH numbered AS (
    SELECT markup,
           ROW_NUMBER() OVER (ORDER BY markup) AS rn,       
           COUNT(*) OVER () AS total     
    FROM price_comparison )
SELECT (ROUND(AVG(markup),2)) AS median_markup 
FROM numbered WHERE rn IN (FLOOR((total + 1)/2) , CEIL((total + 1)/2));

--  Q2 which salts have the highest typical markup and which three brands are most marked up in each?

WITH numbered AS (                       
		   SELECT salt_key, 
                  markup,
                  ROW_NUMBER() OVER (PARTITION BY salt_key ORDER BY markup) AS rn,
                  COUNT(*) OVER (PARTITION BY salt_key) AS cnt
           FROM price_comparison
),
    middle AS (                              
               SELECT salt_key, markup, cnt
               FROM numbered
               WHERE rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2))
),
    top_salts AS (
                   SELECT salt_key,
                   MAX(cnt) AS brands,
                   ROUND(AVG(markup),2) AS median_markup
	               FROM middle
				   GROUP BY salt_key HAVING MAX(cnt) >=5 ORDER BY median_markup DESC LIMIT 20 ),
     ranked AS (
                 SELECT DISTINCT salt_key,
				 name,
                 manufacturer_name, 
                 brand_ppu,
                 markup
                 FROM price_comparison),
    ranked_n AS ( SELECT salt_key,
                         name,
                         manufacturer_name,
                         brand_ppu,
                         markup,
                        ROW_NUMBER() OVER (PARTITION BY salt_key ORDER BY markup DESC, name ) AS rn
                 FROM ranked)
     SELECT t.salt_key,t.median_markup,
			r.name,r.manufacturer_name,r.brand_ppu,r.markup,r.rn
	 FROM top_salts AS t INNER JOIN ranked_n AS r 
     ON t.salt_key = r.salt_key
     WHERE r.rn <=3 ORDER BY t.median_markup DESC, t.salt_key, r.rn;

-- Q3 Annual savings across Chronic salts

-- Q3a: yearly cost per salt and the saving (8 common chronic medicines, one tablet a day)

WITH numbered AS (
		      SELECT salt_key, 
                     brand_ppu,
                     jan_avg_ppu,
                     ROW_NUMBER() OVER (PARTITION BY salt_key ORDER BY brand_ppu) AS rn,
                     COUNT(*) OVER (PARTITION BY salt_key) AS cnt
			FROM price_comparison
            WHERE salt_key IN ('telmisartan 40mg', 'amlodipine 5mg', 'losartan 50mg','atorvastatin 10mg', 'rosuvastatin 10mg',
                       'glimepiride 1mg', 'glimepiride 2mg','metformin 500mg', 'clopidogrel 75mg' ) ),
	 middle AS (
            SELECT salt_key, 
            brand_ppu,
            jan_avg_ppu
            FROM numbered WHERE rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2)) ),
	salt_prices AS (
            SELECT salt_key,
                   MIN(jan_avg_ppu) AS jan_ppu,
	               ROUND(AVG(brand_ppu), 4) AS median_brand_ppu
            FROM middle GROUP BY salt_key),
	annual AS (
           SELECT salt_key,
                  ROUND((median_brand_ppu * 365),2) AS annual_brand_cost,
                  ROUND((jan_ppu * 365),2) AS annual_jan_cost
		   FROM salt_prices),
   annual_saving AS (
		  SELECT salt_key,
                 annual_brand_cost,
                 annual_jan_cost,
				 ROUND((annual_brand_cost - annual_jan_cost),2) AS annual_saving_cost
          FROM annual WHERE salt_key NOT IN ('glimepiride 1mg'))
SELECT salt_key, 
       annual_brand_cost, 
       annual_jan_cost, 
       annual_saving_cost
FROM annual_saving ORDER BY annual_saving_cost DESC;

-- Q3b: total yearly saving for the 8-medicine basket

WITH numbered AS (
    SELECT salt_key,
           brand_ppu,
           jan_avg_ppu,
           ROW_NUMBER() OVER (PARTITION BY salt_key ORDER BY brand_ppu) AS rn,
           COUNT(*) OVER (PARTITION BY salt_key) AS cnt
    FROM price_comparison
    WHERE salt_key IN ('telmisartan 40mg', 'amlodipine 5mg', 'losartan 50mg',
                       'atorvastatin 10mg', 'rosuvastatin 10mg',
                       'glimepiride 1mg', 'glimepiride 2mg',
                       'metformin 500mg', 'clopidogrel 75mg')
),
middle AS (
    SELECT salt_key, brand_ppu, jan_avg_ppu
    FROM numbered
    WHERE rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2))
),
salt_prices AS (
    SELECT salt_key,
           MIN(jan_avg_ppu) AS jan_ppu,
           ROUND(AVG(brand_ppu), 4) AS median_brand_ppu
    FROM middle
    GROUP BY salt_key
),
annual AS (
    SELECT salt_key,
           ROUND(median_brand_ppu * 365, 2) AS annual_brand_cost,
           ROUND(jan_ppu * 365, 2) AS annual_jan_cost
    FROM salt_prices
),
annual_saving AS (
    SELECT salt_key,
           annual_brand_cost,
           annual_jan_cost,
           ROUND(annual_brand_cost - annual_jan_cost, 2) AS annual_saving_cost
    FROM annual
    WHERE salt_key NOT IN ('glimepiride 1mg')
)
SELECT ROUND(SUM(annual_saving_cost), 2) AS total_annual_saving
FROM annual_saving;

-- Q4 which manufacturers have the largest share of their brands in the most marked up quarter of the market?

 WITH tiered AS (
             SELECT manufacturer_name,
                    markup,
                    NTILE(4) OVER (ORDER BY markup) AS tier 
			 FROM price_comparison) 
      SELECT manufacturer_name,
             COUNT(*) AS brands,
             ROUND(100* SUM(CASE WHEN tier = 4 THEN 1 ELSE 0 END)/ COUNT(*),2) AS pct_top_tier
	  FROM tiered GROUP BY manufacturer_name HAVING COUNT(*) >=50 ORDER BY pct_top_tier DESC LIMIT 15;
      
-- Q5  for each salt, how widely do brand prices differ (10th to 90th percentile), ignoring extreme prices?

WITH top10_90ppu AS (
             SELECT salt_key,
                    brand_ppu,
                    NTILE(10) OVER(PARTITION BY salt_key ORDER BY brand_ppu) AS decile
             FROM price_comparison)                    
SELECT salt_key,
       COUNT(*) AS brands,
       ROUND((MAX(CASE WHEN decile = 1 THEN brand_ppu END)),2) AS p10_ppu,
       ROUND((MAX(CASE WHEN decile = 9 THEN brand_ppu END)),2) AS p90_ppu,
       ROUND(MAX(CASE WHEN decile = 9 THEN brand_ppu END)/MAX(CASE WHEN decile = 1 THEN brand_ppu END), 2) 
       AS spread_ratio
FROM top10_90ppu
GROUP BY salt_key
HAVING COUNT(*) >= 10
ORDER BY spread_ratio DESC
LIMIT 15;
