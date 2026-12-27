USE india_medicine_pricing;
SELECT short_composition1, short_composition2
FROM raw_branded_medicines
WHERE is_discontinued = 'FALSE'
  AND pack_size_label LIKE '%tablet%'
  AND short_composition2 <> ''
LIMIT 15;

SELECT salt_count, COUNT(*) AS jan_rows
FROM ( SELECT generic_name,
       salt_count, 
       CASE 
        WHEN salt_count = 1 THEN salt_a
        WHEN salt_count = 2 THEN CONCAT(LEAST(salt_a,salt_b), ' + ', GREATEST(salt_a,salt_b))
        ELSE NULL
	   END AS salt_key
       FROM ( SELECT generic_name,
              salt_count,
              name_step4,
              SUBSTRING_INDEX(name_step4, ' + ', 1) AS salt_a,
              SUBSTRING_INDEX(name_step4, ' + ', -1) AS salt_b
       FROM (SELECT generic_name,
                    name_step4,
                    CAST((LENGTH(name_step4) - LENGTH(REPLACE(name_step4, ' + ', ''))) / 3 + 1 AS UNSIGNED) AS salt_count 
	         FROM ( SELECT generic_name,
                    REGEXP_REPLACE(name_step3, ' and |, ', ' + ') as name_step4
                    FROM ( SELECT generic_name,
                                  REGEXP_REPLACE(name_step2, '([0-9]) (mg|mcg|g|ml|iu)', '$1$2') as name_step3
	                       FROM   
                               ( SELECT generic_name,
                                        TRIM(REGEXP_REPLACE(REGEXP_REPLACE(LOWER(generic_name), '\\b(tablets|tablet|capsules|capsule|ip|bp|usp)\\b', ''), '\\s+', ' ')) AS name_step2 
	                             FROM raw_jan_aushadhi
                                 WHERE (generic_name LIKE '%tablet%' OR generic_name LIKE '%capsule%')
                                 AND NOT (generic_name REGEXP 'release|gastro|dispersible|chewable|sustained|prolonged|extended|modified|delayed|soluble|effervescent|sublingual') 
                               )AS t 
	                    ) AS u
                 ) AS v
	      ) AS w 
 ) AS x ) AS y
 GROUP BY salt_count
 ORDER BY salt_count;
 
USE india_medicine_pricing;
DROP TABLE IF EXISTS clean_branded;
CREATE TABLE clean_branded AS 
WITH b_scoped AS ( SELECT id, 
					      name, 
                          manufacturer_name, 
                          price, 
                          pack_size_label, 
                          short_composition1, 
                          short_composition2 
                   FROM raw_branded_medicines 
				   WHERE is_discontinued  = 'FALSE' AND (pack_size_label LIKE '%tablet%' OR pack_size_label LIKE '%capsule%')
                   AND NOT (pack_size_label LIKE '% sr%' OR pack_size_label LIKE '% dt%')
                   AND CAST(PRICE AS decimal(12,2)) > 0),
	 b_clean AS ( SELECT  id, 
                          name, 
                          manufacturer_name, 
                          price,
                          pack_size_label,
                          short_composition1,
                          short_composition2,
                          LOWER( TRIM(REGEXP_REPLACE( REGEXP_REPLACE( short_composition1, '\[()]', ''),'\\s+',' ') )) AS c1,
                          LOWER( TRIM( REGEXP_REPLACE( REGEXP_REPLACE( short_composition2, '\[()]', ''), '\\s+',' '))) AS c2 
                   FROM b_scoped),
      b_typed AS ( SELECT id,
						  name,
                          manufacturer_name,
                          CASE WHEN pack_size_label LIKE '%capsule%' THEN 'capsule' ELSE 'tablet' END AS dosage_form,
                          CAST(REGEXP_SUBSTR(pack_size_label, '[0-9]+') AS UNSIGNED) AS pack_qty,
                          CAST(price AS DECIMAL(10,2)) AS price_num, 
                          CASE WHEN c2 = '' THEN c1 ELSE CONCAT(LEAST(c1,c2), ' + ', GREATEST(c1,c2)) END AS salt_key
				   FROM b_clean),
     b_final AS ( SELECT id, 
						 name, 
                         manufacturer_name, 
                         dosage_form, 
                         pack_qty, 
                         price_num, 
                         salt_key,
                         ROUND(price_num / pack_qty, 4) AS price_per_unit
				   FROM b_typed)
SELECT id, name, manufacturer_name, dosage_form, pack_qty,
       price_num, price_per_unit, salt_key
FROM b_final;

SELECT COUNT(*) FROM clean_branded WHERE salt_key IS NULL OR pack_qty = 0;

SELECT name , pack_size_label,
       CAST(REGEXP_SUBSTR(pack_size_label, '[0-9]+') AS UNSIGNED) AS pack_qty,
       CASE WHEN pack_size_label LIKE '%capsule%' THEN 'capsule' 
       ELSE 'tablet' END AS dosage_form
FROM raw_branded_medicines WHERE is_discontinued = 'FALSE' 
AND (pack_size_label LIKE '%tablet%' OR pack_size_label LIKE '%capsule%')
AND NOT (pack_size_label LIKE '%sr%' OR pack_size_label LIKE '%dt%')
LIMIT 20;

SELECT COUNT(*) FROM raw_branded_medicines
WHERE is_discontinued = 'FALSE' 
AND (pack_size_label LIKE '%tablet%' OR pack_size_label LIKE '%capsule%')
AND NOT (pack_size_label LIKE '%sr%' OR pack_size_label LIKE '%dt%')
AND REGEXP_SUBSTR(pack_size_label, '[0-9]+') IS NULL;

SELECT name, pack_size_label, c1,c2,
       CASE WHEN c2 = '' THEN c1
            ELSE CONCAT(LEAST(c1,c2), ' + ', GREATEST(c1,c2))
	   END AS salt_key
FROM (
       SELECT name,pack_size_label, 	
              LOWER( TRIM(REGEXP_REPLACE( REGEXP_REPLACE( short_composition1, '[()]', ''),'\\s+',' ') )) AS c1,
              LOWER( TRIM( REGEXP_REPLACE( REGEXP_REPLACE( short_composition2, '[()]', ''), '\\s+',' '))) AS c2
FROM raw_branded_medicines
WHERE is_discontinued = 'FALSE') AS t LIMIT 20; 	

SELECT generic_name,
       unit_size,
       CAST(REGEXP_SUBSTR(unit_size , '[0-9]+')AS UNSIGNED) AS pck_qty,
       CASE WHEN generic_name LIKE '%capsule%' THEN 'capsule'
            ELSE 'tablet' 
	   END AS dosage_form,
       CAST(mrp AS DECIMAL(10,2)) AS mrp_num
FROM raw_jan_aushadhi
WHERE (generic_name LIKE '%capsule%' OR generic_name LIKE '%tablet%')
AND NOT (generic_name REGEXP 'release|gastro|dispersible|chewable|sustained|prolonged|extended|modified|delayed|soluble|effervescent|sublingual')
LIMIT 20;

SELECT COUNT(*)
FROM raw_jan_aushadhi
WHERE (generic_name LIKE '%tablet%' OR generic_name LIKE '%capsule%')
  AND NOT (generic_name REGEXP 'release|gastro|dispersible|chewable|sustained|prolonged|extended|modified|delayed|soluble|effervescent|sublingual');

SELECT REGEXP_REPLACE(LOWER(generic_name), '\\b(tablets|tablet|capsules|capsule|ip|bp|usp)\\b', '') AS name_step1,
       TRIM(REGEXP_REPLACE(REGEXP_REPLACE(LOWER(generic_name), '\\b(tablets|tablet|capsules|capsule|ip|bp|usp)\\b', ''), '\\s+', ' ')) AS name_step2 
FROM raw_jan_aushadhi 
WHERE (generic_name LIKE '%tablet%' OR generic_name LIKE '%capsule%')
AND NOT (generic_name REGEXP 'release|gastro|dispersible|chewable|sustained|prolonged|extended|modified|delayed|soluble|effervescent|sublingual')
LIMIT 20;

DROP TABLE IF EXISTS clean_jan_aushadhi;
CREATE TABLE clean_jan_aushadhi AS      
WITH jan_scoped AS ( 
                   SELECT generic_name,
						  unit_size,
                          mrp,
                          TRIM(REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(LOWER(generic_name),'[()]',''),
                          '\\b(tablets|tablet|capsules|capsule|ip|bp|usp|gastro[ -]resist(ant|ance))\\b', ''), '\\s+', ' ')) AS name_step2
				   FROM raw_jan_aushadhi
				   WHERE (generic_name LIKE '%tablet%' OR generic_name LIKE '%capsule%')
                   AND (CAST(mrp AS DECIMAL(12,2)) > 0)
                   AND NOT (generic_name REGEXP 'release|dispersible|chewable|sustained|prolonged|extended|modified|delayed|soluble|effervescent|sublingual') ),
     jan_step3 AS ( SELECT generic_name,
						   unit_size,
                           mrp,
						   name_step2,
						   REGEXP_REPLACE(name_step2, '([0-9]) (mg|mcg|g|ml|iu)', '$1$2') AS name_step3
					FROM jan_scoped),
	jan_step4 AS ( SELECT generic_name,
                          unit_size,
                          mrp,
                          name_step3,
						  REGEXP_REPLACE(name_step3, ' and |, ', ' + ') as name_step4
				   FROM jan_step3),
	jan_step5 AS ( SELECT generic_name,
                          unit_size,
                          mrp,
                          name_step4,
                          CAST((LENGTH(name_step4) - LENGTH(REPLACE(name_step4, ' + ', ''))) / 3 + 1 AS UNSIGNED) AS salt_count 
				   FROM jan_step4),
	jan_step6 AS ( SELECT generic_name,
                          unit_size,
						  mrp,
                          salt_count,
                          name_step4,
                          SUBSTRING_INDEX(name_step4, ' + ', 1) AS salt_a,
                          SUBSTRING_INDEX(name_step4, ' + ', -1) AS salt_b
                   FROM jan_step5),
    jan_step7 AS ( SELECT generic_name,
						  unit_size,
                          mrp,
						  salt_count, 
						  CASE 
						  WHEN salt_count = 1 THEN salt_a
						  WHEN salt_count = 2 THEN CONCAT(LEAST(salt_a,salt_b), ' + ', GREATEST(salt_a,salt_b))
						  ELSE NULL
						  END AS salt_key
					FROM jan_step6),
	jan_typed AS ( SELECT generic_name,
                          salt_key,
                          CASE WHEN generic_name LIKE '%capsule%' THEN 'capsule' 
							   ELSE 'tablet' END AS dosage_form,
						 CAST(REGEXP_SUBSTR(unit_size, '([0-9]+)') AS UNSIGNED) AS pack_qty,
						 CAST(mrp AS DECIMAL(10,2)) AS mrp_num
				   FROM jan_step7),
	jan_final AS ( SELECT generic_name,
                          salt_key,
                          dosage_form,
						  pack_qty,
                          mrp_num,
                          ROUND(mrp_num /  pack_qty,4) AS price_per_unit
				  FROM jan_typed)
SELECT generic_name, salt_key, dosage_form, pack_qty, mrp_num, price_per_unit
FROM jan_final WHERE salt_key IS NOT NULL;

SELECT b.name, b.salt_key 
FROM clean_branded AS b LEFT JOIN clean_jan_aushadhi AS j  
ON b.salt_key = j.salt_key AND b.dosage_form = j.dosage_form  
WHERE j.salt_key IS NULL LIMIT 10;

SELECT generic_name, salt_key 
FROM clean_jan_aushadhi WHERE salt_key LIKE  '%fexofenadine%' 
OR salt_key LIKE  '%clavul%' OR salt_key LIKE '%hydroxyzine%' 
ORDER BY salt_key;

SELECT COUNT(DISTINCT id) as dist_count
FROM clean_jan_aushadhi AS j INNER JOIN clean_branded AS b 
ON b.salt_key = j.salt_key;

SELECT b.salt_key,
       COUNT(*) AS unmatched_rows
FROM clean_branded AS b
LEFT JOIN clean_jan_aushadhi AS j
       ON b.salt_key = j.salt_key
      AND b.dosage_form = j.dosage_form
WHERE j.salt_key IS NULL
GROUP BY b.salt_key
ORDER BY unmatched_rows DESC
LIMIT 20;


SELECT salt_key,
       ROUND(AVG(price_per_unit), 4) AS jan_avg_ppu,
       COUNT(*)                      AS jan_rows
FROM clean_jan_aushadhi
GROUP BY salt_key
ORDER BY jan_rows DESC;

SELECT salt_key,
       COUNT(*) AS brands,
       ROUND(AVG(brand_ppu),2) AS avg_brand_ppu,
       MIN(jan_avg_ppu) AS jan_avg_ppu,
       ROUND(AVG(markup),2) AS avg_markup
FROM price_comparison GROUP BY salt_key
HAVING COUNT(*) >= 5 ORDER BY avg_markup DESC LIMIT 20;

SELECT salt_key, COUNT(*) AS brands FROM price_comparison
WHERE  salt_key IN ('telmisartan 40mg', 'amlodipine 5mg', 'losartan 50mg',
                       'atorvastatin 10mg', 'rosuvastatin 10mg',
                       'glimepiride 1mg', 'glimepiride 2mg',
                       'metformin 500mg', 'clopidogrel 75mg')
GROUP BY salt_key ORDER BY brands DESC LIMIT 30;

SELECT DISTINCT manufacturer_name FROM clean_branded WHERE manufacturer_name LIKE 'Sanofi%';


SELECT name, manufacturer_name, pack_qty, price_num, price_per_unit
FROM clean_branded
WHERE salt_key = 'cefuroxime 500mg'
ORDER BY price_per_unit ASC
LIMIT 5;

SELECT name, manufacturer_name, pack_qty, price_num, price_per_unit
FROM clean_branded
WHERE salt_key = 'cefuroxime 500mg'
ORDER BY price_per_unit DESC
LIMIT 5;














