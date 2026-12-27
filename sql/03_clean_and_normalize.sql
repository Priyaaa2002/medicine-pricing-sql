-- 03: build two clean tables, clean_jan_aushadhi and clean_branded.
-- Both get the same matching key (salt_key = salt name + strength, lower case)- a branded can be joined to its jan aushadhi price
-- Run after 01 and 02.

USE india_medicine_pricing;

DROP TABLE IF EXISTS clean_jan_aushadhi;

-- jan_scoped: keep plain tablets/capsules with a price above 0 (drop slow-release, chewable etc).
-- Lower-case the name, remove brackets and words like tablet, IP, sodium, hydrochloride- (but keep sodium/potassium chloride), and collapse extra spaces.

CREATE TABLE clean_jan_aushadhi AS      
WITH jan_scoped AS ( 
                   SELECT generic_name,
						  unit_size,
                          mrp,
                          TRIM(REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE(LOWER(generic_name),'clavulanic acid','clavulanate'),'[()]', ''),
                          '\\b(tablets|tablet|capsules|capsule|ip|bp|usp|gastro[ -]resist(ant|ance)|(di|mono)?hydrochloride|sodium|potassium|axetil|proxetil)\\b(?! chloride)', ''),
                          '\\s+', ' ')) AS name_step2
				   FROM raw_jan_aushadhi
				   WHERE (generic_name LIKE '%tablet%' OR generic_name LIKE '%capsule%')
                   AND (CAST(mrp AS DECIMAL(12,2)) > 0)
                   AND NOT (generic_name REGEXP 'release|dispersible|chewable|sustained|prolonged|extended|modified|delayed|soluble|effervescent|sublingual') ),
     -- jan_step3: write strengths without a space, so '100 mg' becomes '100mg'.
     jan_step3 AS ( SELECT generic_name,
						   unit_size,
                           mrp,
						   name_step2,
						   REGEXP_REPLACE(name_step2, '([0-9]) (mg|mcg|g|ml|iu)', '$1$2') AS name_step3
					FROM jan_scoped),
	-- jan_step4: if a name lists more than one salt ("A and B" or "A, B"), join them with ' + ' so every combination looks the same.
	jan_step4 AS ( SELECT generic_name,
                          unit_size,
                          mrp,
                          name_step3,
						  REGEXP_REPLACE(name_step3, ' and |, ', ' + ') as name_step4
				   FROM jan_step3),
	-- jan_step5: count how many salts are in the name (number of ' + ' signs, plus 1).
	jan_step5 AS ( SELECT generic_name,
                          unit_size,
                          mrp,
                          name_step4,
                          CAST((LENGTH(name_step4) - LENGTH(REPLACE(name_step4, ' + ', ''))) / 3 + 1 AS UNSIGNED) AS salt_count 
				   FROM jan_step4),
	-- jan_step6: split the name into its first salt (salt_a) and its last salt (salt_b).
	jan_step6 AS ( SELECT generic_name,
                          unit_size,
						  mrp,
                          salt_count,
                          name_step4,
                          SUBSTRING_INDEX(name_step4, ' + ', 1) AS salt_a,
                          SUBSTRING_INDEX(name_step4, ' + ', -1) AS salt_b
                   FROM jan_step5),
    -- jan_step7: build salt_key. One salt: use it as it is. Two salts: put them in A-Z order so "A + B" and "B + A" match. Three or more: leave it empty (NULL) and drop the row later.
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
	-- jan_typed: tablet or capsule, and the pack size and price turned into real numbers.
	jan_typed AS ( SELECT generic_name,
                          salt_key,
                          CASE WHEN generic_name LIKE '%capsule%' THEN 'capsule' 
							   ELSE 'tablet' END AS dosage_form,
						 CAST(REGEXP_SUBSTR(unit_size, '([0-9]+)') AS UNSIGNED) AS pack_qty,
						 CAST(mrp AS DECIMAL(10,2)) AS mrp_num
				   FROM jan_step7),
	-- jan_final: price per tablet or capsule = pack price divided by pack size.
	jan_final AS ( SELECT generic_name,
                          salt_key,
                          dosage_form,
						  pack_qty,
                          mrp_num,
                          ROUND(mrp_num /  pack_qty,4) AS price_per_unit
				  FROM jan_typed)
-- final step: keep only the rows that got a salt_key.
SELECT generic_name, salt_key, dosage_form, pack_qty, mrp_num, price_per_unit
FROM jan_final WHERE salt_key IS NOT NULL;

DROP TABLE IF EXISTS clean_branded;

-- b_scoped: keep only active (not discontinued) plain tablets/capsules with a price above 0, and drop SR and DT forms.
-- b_clean: same name cleaning as the Jan side,applied to both salt columns (c1 and c2).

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
                          TRIM(REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE(LOWER(short_composition1),'clavulanic acid','clavulanate'), 
                              '[()]', ''),'\\b((di|mono)?hydrochloride|sodium|potassium|axetil|proxetil)\\b(?! chloride)', ''),'\\s+', ' ')) AS c1,
                           TRIM(REGEXP_REPLACE(REGEXP_REPLACE(REGEXP_REPLACE(REPLACE(LOWER(short_composition2),'clavulanic acid','clavulanate'),
                              '[()]', ''),'\\b((di|mono)?hydrochloride|sodium|potassium|axetil|proxetil)\\b(?! chloride)', ''),'\\s+', ' ')) AS c2
                   FROM b_scoped),
      -- b_typed: tablet or capsule, pack size and price as numbers, and salt_key (two salts in A-Z order, or one salt if the second is empty).
      b_typed AS ( SELECT id,
						  name,
                          manufacturer_name,
                          CASE WHEN pack_size_label LIKE '%capsule%' THEN 'capsule' ELSE 'tablet' END AS dosage_form,
                          CAST(REGEXP_SUBSTR(pack_size_label, '[0-9]+') AS UNSIGNED) AS pack_qty,
                          CAST(price AS DECIMAL(10,2)) AS price_num, 
                          CASE WHEN c2 = '' THEN c1 ELSE CONCAT(LEAST(c1,c2), ' + ', GREATEST(c1,c2)) END AS salt_key
				   FROM b_clean),
     -- b_final: price per tablet or capsule = pack price divided by pack size.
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

-- quick check of the row counts (expect 946 Jan rows and 153,852 branded rows).
SELECT COUNT(*) FROM clean_jan_aushadhi;
SELECT COUNT(*) FROM clean_branded; 

-- indexes so the join on salt_key is fast (salt_key(100) = first 100 characters, needed because the column is TEXT).
CREATE INDEX idx_jan_key ON clean_jan_aushadhi (salt_key(100), dosage_form); 
CREATE INDEX idx_brand_key ON clean_branded (salt_key(100), dosage_form); 
SHOW INDEX FROM clean_jan_aushadhi; 
SHOW INDEX FROM clean_branded;
