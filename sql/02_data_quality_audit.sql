USE india_medicine_pricing;
SELECT 
      COUNT(*) AS Total_rows,
      SUM(CASE WHEN price IS NULL OR price = '' THEN 1 ELSE 0 END) AS Blank_price,
      SUM(CASE WHEN short_composition1 IS NULL OR short_composition1 = '' THEN 1 ELSE 0 END) AS Blank_composition
FROM raw_branded_medicines;

SELECT is_discontinued, 
	   COUNT(*) AS Row_count, 
       ROUND( COUNT(*) * 100.0 / (SELECT COUNT(*) FROM raw_branded_medicines),2) AS pct
FROM raw_branded_medicines GROUP BY is_discontinued;

SELECT  type,  COUNT(*)  AS row_count 
FROM raw_branded_medicines GROUP BY type ORDER BY row_count DESC LIMIT 10;

SELECT pack_size_label , COUNT(*) AS row_count
FROM raw_branded_medicines GROUP BY pack_size_label ORDER BY row_count DESC LIMIT 15;

SELECT COUNT(*) FROM raw_branded_medicines
WHERE CAST(price AS DECIMAL(12,2)) <=0;

SELECT MAX(CAST(price AS DECIMAL(12,2))) AS max_price,
       MIN(CAST(price AS DECIMAL(12,2))) AS min_price
FROM raw_branded_medicines;

SELECT * FROM raw_branded_medicines ORDER BY CAST(price AS DECIMAL(12,2)) DESC LIMIT 10;
SELECT * FROM raw_branded_medicines WHERE CAST(price AS DECIMAL(12,2)) <=0;

SELECT COUNT(*) FROM raw_branded_medicines 
WHERE is_discontinued = 'FALSE' AND (pack_size_label LIKE '%tablet%' OR pack_size_label LIKE '%capsule%');

SELECT COUNT(*) FROM raw_branded_medicines 
WHERE is_discontinued = 'FALSE' 
      AND (pack_size_label LIKE '%tablet%' OR pack_size_label LIKE '%capsule%') 
      AND (pack_size_label LIKE '% sr%' OR pack_size_label LIKE '% dt%');





