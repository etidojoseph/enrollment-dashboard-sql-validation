/* =====================================================================
   WEEK 2, STAGE S6: CATEGORICAL CLEANING (learners and programs)
   File    : week2_S6.sql
   Raw data: Not changed. Every query below only reads.
   ===================================================================== */


/* =====================================================================
   W2-Q20 (PART A): PROFILE OF EVERY CATEGORY COLUMN
   Question: For each category column, how many spellings exist as stored,
             and how many remain after trimming spaces and ignoring case?
   Method  : Stack the columns into one long list (column name, value),
             then count NULLs, blanks, distinct spellings and values with
             extra spaces for each column.
             A big drop from distinct_as_stored to distinct_trim_upper
             means the extra spellings are only case or spacing.
   Rule    : This query only measures. Nothing is changed.
   ===================================================================== */
WITH cols AS (
  SELECT 'learners_demographics' AS tbl, 'gender' AS col, gender AS v FROM learners_demographics
  UNION ALL SELECT 'learners_demographics', 'home_country',       home_country       FROM learners_demographics
  UNION ALL SELECT 'learners_demographics', 'base_institution',   base_institution   FROM learners_demographics
  UNION ALL SELECT 'learners_demographics', 'ex_college_faculty', ex_college_faculty FROM learners_demographics
  UNION ALL SELECT 'learners_demographics', 'academic_major',     academic_major     FROM learners_demographics
  UNION ALL SELECT 'learners_demographics', 'degree_level',       degree_level       FROM learners_demographics
  UNION ALL SELECT 'organization_programs', 'program_name',          program_name          FROM organization_programs
  UNION ALL SELECT 'organization_programs', 'program_category',      program_category      FROM organization_programs
  UNION ALL SELECT 'organization_programs', 'managing_organization', managing_organization FROM organization_programs
  UNION ALL SELECT 'organization_programs', 'host_country',          host_country          FROM organization_programs
  UNION ALL SELECT 'organization_programs', 'funding_category',      funding_category      FROM organization_programs
)
SELECT tbl AS table_name,
       col AS column_name,
       COUNT(*) AS total_rows,
       COUNT(*) FILTER (WHERE v IS NULL) AS nulls,
       COUNT(*) FILTER (WHERE TRIM(v) = '') AS blanks,
       COUNT(DISTINCT v) AS distinct_as_stored,
       COUNT(DISTINCT UPPER(TRIM(v))) AS distinct_trim_upper,
       COUNT(*) FILTER (WHERE v <> TRIM(v)) AS with_extra_spaces
FROM cols
GROUP BY tbl, col
ORDER BY tbl, col;


/* =====================================================================
   W2-Q20 (PART B): SPELLINGS THAT DIFFER ONLY BY CASE OR SPACES
   Question: Exactly which stored spellings collapse into the same value
             after TRIM and UPPER?
   Method  : Count rows per stored spelling, then group the spellings by
             their trimmed upper-case form. Keep only groups with more than
             one spelling. Square brackets make spaces visible.
   Rule    : This query only lists. Nothing is changed. Values that differ
             in more than case or spacing (for example F and Female) do not
             appear here, because they are different text.
   ===================================================================== */
WITH cols AS (
  SELECT 'learners_demographics.gender' AS col, gender AS v FROM learners_demographics
  UNION ALL SELECT 'learners_demographics.home_country',       home_country       FROM learners_demographics
  UNION ALL SELECT 'learners_demographics.ex_college_faculty', ex_college_faculty FROM learners_demographics
  UNION ALL SELECT 'learners_demographics.academic_major',     academic_major     FROM learners_demographics
  UNION ALL SELECT 'learners_demographics.degree_level',       degree_level       FROM learners_demographics
  UNION ALL SELECT 'organization_programs.funding_category',   funding_category   FROM organization_programs
),
spellings AS (
  SELECT col, UPPER(TRIM(v)) AS same_when_trimmed_and_upper, v, COUNT(*) AS n
  FROM cols
  WHERE v IS NOT NULL
  GROUP BY col, UPPER(TRIM(v)), v
)
SELECT col AS column_name,
       same_when_trimmed_and_upper,
       COUNT(*) AS spellings_found,
       STRING_AGG('[' || v || ']', ' + ' ORDER BY v) AS stored_spellings,
       SUM(n) AS rows_covered
FROM spellings
GROUP BY col, same_when_trimmed_and_upper
HAVING COUNT(*) > 1
ORDER BY col, same_when_trimmed_and_upper;


/* =====================================================================
   W2-Q21 (PART A): BUILD THE CATEGORY MAPPING TABLE
   Purpose : Record, for every stored spelling, the clean value it maps to
             and the rule used. The cleaning is then a visible lookup
             table that anyone can read, instead of hidden logic.
   Columns : gender, home_country, ex_college_faculty, academic_major,
             degree_level (learners) and funding_category (programs).
   Two value columns:
     clean_value : changes ONLY letter case and spaces. Values that differ
                   in anything else stay distinct (F stays F, PARTIAL stays
                   PARTIAL, B.Sc. stays B.Sc.). This keeps meaningful
                   distinctions.
     group_value : the value used for charts and comparisons. It equals
                   clean_value except for two team assumptions:
                     gender F -> Female, gender M -> Male,
                     funding PARTIAL -> Partial Scholarship.
                   They are abbreviations, not case variants. Changing or
                   removing an assumption means editing one mapping row.
   Case rule: Within spellings that differ only by case or spaces, the
             clean spelling is the one that is not all lowercase and not
             all uppercase. If several qualify, the most common.
   Other   : NULL values are not in the table. They are handled in the
             clean view.
   Raw data: Not changed. The table is created in the clean schema. It can
             be rebuilt by running this block again.
   ===================================================================== */
CREATE SCHEMA IF NOT EXISTS clean;
-- CASCADE also drops the clean views that read this table. They are rebuilt
-- by W2-Q22 (Part A), so run W2-Q22 (Part A) again after any rebuild of the map.
DROP TABLE IF EXISTS clean.category_map CASCADE;
CREATE TABLE clean.category_map AS
WITH cols AS (
  SELECT 'gender' AS column_name, gender AS v FROM learners_demographics
  UNION ALL SELECT 'home_country',       home_country       FROM learners_demographics
  UNION ALL SELECT 'ex_college_faculty', ex_college_faculty FROM learners_demographics
  UNION ALL SELECT 'academic_major',     academic_major     FROM learners_demographics
  UNION ALL SELECT 'degree_level',       degree_level       FROM learners_demographics
  UNION ALL SELECT 'funding_category',   funding_category   FROM organization_programs
),
counted AS (
  -- one row per stored spelling, with its trimmed form and group key
  SELECT column_name, v AS stored_value, TRIM(v) AS trimmed_value,
         UPPER(TRIM(v)) AS group_key, COUNT(*) AS rows_covered
  FROM cols
  WHERE v IS NOT NULL
  GROUP BY column_name, v
),
ranked AS (
  -- within each group, rank the spellings: prefer mixed case, then the
  -- most common
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY column_name, group_key
                            ORDER BY (trimmed_value = LOWER(trimmed_value)),
                                     (trimmed_value = UPPER(trimmed_value)),
                                     rows_covered DESC, trimmed_value) AS pick
  FROM counted
),
canonical AS (
  SELECT column_name, group_key, trimmed_value AS canonical_value
  FROM ranked
  WHERE pick = 1
),
mapped AS (
  SELECT c.column_name, c.stored_value, c.trimmed_value, c.rows_covered,
         k.canonical_value AS clean_value,
         CASE WHEN c.column_name = 'gender' AND c.group_key = 'F' THEN 'Female'
              WHEN c.column_name = 'gender' AND c.group_key = 'M' THEN 'Male'
              WHEN c.column_name = 'funding_category' AND c.group_key = 'PARTIAL' THEN 'Partial Scholarship'
              WHEN c.column_name = 'home_country' AND c.group_key = 'CAN' THEN 'Canada'
              WHEN c.column_name = 'home_country' AND c.group_key = 'DEU' THEN 'Germany'
              WHEN c.column_name = 'home_country' AND c.group_key = 'EGY' THEN 'Egypt'
              WHEN c.column_name = 'home_country' AND c.group_key = 'GHA' THEN 'Ghana'
              WHEN c.column_name = 'home_country' AND c.group_key = 'IND' THEN 'India'
              WHEN c.column_name = 'home_country' AND c.group_key = 'KEN' THEN 'Kenya'
              WHEN c.column_name = 'home_country' AND c.group_key = 'NGA' THEN 'Nigeria'
              WHEN c.column_name = 'home_country' AND c.group_key = 'RWA' THEN 'Rwanda'
              WHEN c.column_name = 'home_country' AND c.group_key = 'UK'  THEN 'United Kingdom'
              WHEN c.column_name = 'home_country' AND c.group_key = 'USA' THEN 'United States'
              WHEN c.column_name = 'home_country' AND c.group_key = 'ZAF' THEN 'South Africa'
              WHEN c.column_name = 'academic_major' AND c.group_key IN ('CS','COMP SCI','COMPUTER SCIENCE') THEN 'Computer Science'
              WHEN c.column_name = 'academic_major' AND c.group_key IN ('IT','INFORMATION TECHNOLOGY') THEN 'Information Technology'
              WHEN c.column_name = 'academic_major' AND c.group_key IN ('BUSINESS ADMIN','BUSINESS ADMINISTRATION') THEN 'Business Administration'
              ELSE k.canonical_value END AS group_value
  FROM counted c
  JOIN canonical k
    ON k.column_name = c.column_name AND k.group_key = c.group_key
)
SELECT column_name,
       stored_value,
       clean_value,
       CASE WHEN stored_value = clean_value THEN 'No change'
            WHEN stored_value <> trimmed_value AND trimmed_value = clean_value THEN 'Spaces trimmed'
            WHEN stored_value <> trimmed_value THEN 'Letter case unified and spaces trimmed'
            ELSE 'Letter case unified' END AS rule_applied,
       group_value,
       CASE WHEN group_value <> clean_value AND column_name = 'home_country'
                 THEN 'Country code read as country name (team assumption)'
            WHEN group_value <> clean_value THEN 'Abbreviation read as full term (team assumption)'
            ELSE 'Same as clean value' END AS group_rule,
       rows_covered
FROM mapped;


/* =====================================================================
   W2-Q21 (PART B): SUMMARY OF THE MAPPING BY COLUMN
   Question: For each column, how many spellings were found, how many clean
             values and group values result, and how many rows change?
   Note    : gender has fewer rows because NULL gender is not in the table.
   ===================================================================== */
SELECT column_name,
       COUNT(*) AS stored_spellings,
       COUNT(DISTINCT clean_value) AS clean_values,
       COUNT(DISTINCT group_value) AS group_values,
       COUNT(*) FILTER (WHERE rule_applied <> 'No change') AS spellings_changed,
       SUM(rows_covered) FILTER (WHERE rule_applied <> 'No change') AS rows_changed,
       SUM(rows_covered) AS rows_with_a_value
FROM clean.category_map
GROUP BY column_name
ORDER BY column_name;


/* =====================================================================
   W2-Q21 (PART C): EVERY SPELLING THAT CHANGES OR IS GROUPED
   Question: Which stored spellings change, which are grouped by a team
             assumption, and by which rule?
   Method  : List the mapping rows where the clean value differs from the
             stored value, or the group value differs from the clean value.
             Square brackets make spaces visible.
   ===================================================================== */
SELECT column_name,
       '[' || stored_value || ']' AS stored_value,
       clean_value,
       rule_applied,
       group_value,
       group_rule,
       rows_covered
FROM clean.category_map
WHERE rule_applied <> 'No change' OR group_value <> clean_value
ORDER BY column_name, group_value, stored_value;


/* =====================================================================
   W2-Q22 (PART A): BUILD THE CLEAN LEARNER AND PROGRAM VIEWS
   Purpose : Add clean columns beside the original ones, using the mapping
             table from W2-Q21. The original columns are kept as they are.
   Gender  : gender_clean is the case-only clean value (F stays F). 
             gender_group applies the team assumption (F -> Female,
             M -> Male). Where the raw gender is NULL, both show 'Unknown'.
             The raw NULL itself is not changed.
   Funding : funding_category_clean is the case-only clean value (PARTIAL
             stays PARTIAL). funding_group reads PARTIAL as Partial
             Scholarship (team assumption).
   Age     : age_clean is the raw age, except that negative ages (the value
             -4) become NULL. age_flag says why: Valid, Missing in raw
             data, or Negative value set to missing. Missing ages are not
             filled in.
   Rows    : LEFT JOIN keeps every learner and every program row.
   Raw data: Not changed. These are views.
   ===================================================================== */
CREATE OR REPLACE VIEW staging.learners_clean AS
SELECT l.*,
       CASE WHEN l.gender IS NULL THEN 'Unknown' ELSE g.clean_value END AS gender_clean,
       CASE WHEN l.gender IS NULL THEN 'Unknown' ELSE g.group_value END AS gender_group,
       hc.clean_value AS home_country_clean,
       hc.group_value AS home_country_group,
       fc.clean_value AS ex_college_faculty_clean,
       am.clean_value AS academic_major_clean,
       am.group_value AS academic_major_group,
       dl.clean_value AS degree_level_clean,
       CASE WHEN l.age < 0 THEN NULL ELSE l.age END AS age_clean,
       CASE WHEN l.age IS NULL THEN 'Missing in raw data'
            WHEN l.age < 0     THEN 'Negative value set to missing'
            ELSE 'Valid' END AS age_flag
FROM staging.learners_keyed l
LEFT JOIN clean.category_map g  ON g.column_name  = 'gender'             AND g.stored_value  = l.gender
LEFT JOIN clean.category_map hc ON hc.column_name = 'home_country'       AND hc.stored_value = l.home_country
LEFT JOIN clean.category_map fc ON fc.column_name = 'ex_college_faculty' AND fc.stored_value = l.ex_college_faculty
LEFT JOIN clean.category_map am ON am.column_name = 'academic_major'     AND am.stored_value = l.academic_major
LEFT JOIN clean.category_map dl ON dl.column_name = 'degree_level'       AND dl.stored_value = l.degree_level;

CREATE OR REPLACE VIEW staging.programs_clean AS
SELECT p.*,
       f.clean_value AS funding_category_clean,
       f.group_value AS funding_group
FROM staging.programs_keyed p
LEFT JOIN clean.category_map f
       ON f.column_name = 'funding_category' AND f.stored_value = p.funding_category;


/* =====================================================================
   W2-Q22 (PART B): ROW COUNT AND MAPPING GAP CHECK
   Question: Did the clean views keep every row, and does every stored
             value have a clean value?
   Method  : Compare row counts with the raw tables. Count rows where a
             value exists but no clean value was found (a gap in the map).
   ===================================================================== */
SELECT 1 AS n, 'learners_demographics (raw rows)' AS measure, COUNT(*) AS value
FROM learners_demographics
UNION ALL
SELECT 2, 'staging.learners_clean rows', COUNT(*) FROM staging.learners_clean
UNION ALL
SELECT 3, 'organization_programs (raw rows)', COUNT(*) FROM organization_programs
UNION ALL
SELECT 4, 'staging.programs_clean rows', COUNT(*) FROM staging.programs_clean
UNION ALL
SELECT 5, 'Learner rows with a value but no clean value (mapping gap)',
       COUNT(*) FILTER (WHERE (home_country IS NOT NULL AND home_country_clean IS NULL)
                          OR (ex_college_faculty IS NOT NULL AND ex_college_faculty_clean IS NULL)
                          OR (academic_major IS NOT NULL AND academic_major_clean IS NULL)
                          OR (degree_level IS NOT NULL AND degree_level_clean IS NULL)
                          OR (gender IS NOT NULL AND (gender_clean IS NULL OR gender_group IS NULL)))
FROM staging.learners_clean
UNION ALL
SELECT 6, 'Program rows with a value but no clean value (mapping gap)',
       COUNT(*) FILTER (WHERE funding_category IS NOT NULL
                          AND (funding_category_clean IS NULL OR funding_group IS NULL))
FROM staging.programs_clean
UNION ALL
SELECT 7, 'Learner rows with gender_clean = Unknown',
       COUNT(*) FILTER (WHERE gender_clean = 'Unknown')
FROM staging.learners_clean
ORDER BY n;


/* =====================================================================
   W2-Q22 (PART C): AGE CHECK
   Question: How many ages are valid, missing, or negative, and what
             range do the valid ages cover?
   Method  : Group learners by age_flag and show the raw and clean range.
   ===================================================================== */
SELECT age_flag,
       COUNT(*) AS learners,
       MIN(age) AS min_raw_age,
       MAX(age) AS max_raw_age,
       MIN(age_clean) AS min_clean_age,
       MAX(age_clean) AS max_clean_age,
       ROUND(AVG(age_clean), 1) AS mean_clean_age
FROM staging.learners_clean
GROUP BY age_flag
ORDER BY age_flag;


/* =====================================================================
   W2-Q22 (PART D): CLEAN VALUES AND GROUPS FOR GENDER, DEGREE LEVEL AND
                    FUNDING
   Question: After cleaning, which values remain, how are they grouped
             for analysis, and how many rows hold each?
   ===================================================================== */
SELECT 'gender' AS column_name, gender_clean AS clean_value, gender_group AS group_value,
       COUNT(*) AS rows_counted
FROM staging.learners_clean
GROUP BY gender_clean, gender_group
UNION ALL
SELECT 'degree_level', degree_level_clean, degree_level_clean, COUNT(*)
FROM staging.learners_clean
GROUP BY degree_level_clean
UNION ALL
SELECT 'funding_category', funding_category_clean, funding_group, COUNT(*)
FROM staging.programs_clean
GROUP BY funding_category_clean, funding_group
ORDER BY column_name, group_value, clean_value;


/* =====================================================================
   W2-Q23 (PART A): CLEAN THE MATCH CONFIDENCE COLUMN
   Purpose : match_confidence_pct is stored as text. Most values are plain
             numbers (for example 71.5), some carry a % sign (for example
             69.8%), and some are missing. This step builds one numeric
             column and a flag that records the original format.
   Rules   : A trailing % sign is removed and the rest is converted to a
             number. The scale is kept as stored (0 to 100). Missing values
             stay empty. They are not filled in. A value in any other
             format would be flagged 'Unrecognised' and left empty.
   Raw data: Not changed. The original text column stays in the view.
   Chain   : This view reads from staging.registrations_standardised, so it
             also carries the clean dates, lead time flag and statuses.
   ===================================================================== */
CREATE OR REPLACE VIEW staging.registrations_clean AS
SELECT s.*,
       CASE WHEN s.match_confidence_pct IS NULL THEN NULL
            WHEN TRIM(s.match_confidence_pct) ~ '^\d+(\.\d+)?%?$'
                 THEN REPLACE(TRIM(s.match_confidence_pct), '%', '')::numeric
            END AS match_confidence_clean,
       CASE WHEN s.match_confidence_pct IS NULL THEN 'Missing in raw data'
            WHEN TRIM(s.match_confidence_pct) ~ '^\d+(\.\d+)?%$' THEN 'Number with % sign'
            WHEN TRIM(s.match_confidence_pct) ~ '^\d+(\.\d+)?$'  THEN 'Plain number'
            ELSE 'Unrecognised' END AS match_confidence_format
FROM staging.registrations_standardised s;


/* =====================================================================
   W2-Q23 (PART B): FORMATS FOUND AND CONVERSION RESULT
   Question: Which formats does the column hold, were all values
             converted, and what range do they cover?
   Method  : Group registrations by the format flag and show counts, the
             number converted, and the minimum, maximum and mean.
   ===================================================================== */
SELECT match_confidence_format,
       COUNT(*) AS registrations,
       COUNT(match_confidence_clean) AS converted,
       MIN(match_confidence_clean) AS min_value,
       MAX(match_confidence_clean) AS max_value,
       ROUND(AVG(match_confidence_clean), 2) AS mean_value
FROM staging.registrations_clean
GROUP BY match_confidence_format
ORDER BY match_confidence_format;


/* =====================================================================
   W2-Q23 (PART C): SAFETY COUNTS
   Question: Did the clean view keep every row, and is every converted
             value a sensible percentage?
   ===================================================================== */
SELECT 'Registrations in clean view' AS measure, COUNT(*) AS value
FROM staging.registrations_clean
UNION ALL
SELECT 'Unrecognised format',
       COUNT(*) FILTER (WHERE match_confidence_format = 'Unrecognised')
FROM staging.registrations_clean
UNION ALL
SELECT 'Converted values outside 0 to 100',
       COUNT(*) FILTER (WHERE match_confidence_clean < 0 OR match_confidence_clean > 100)
FROM staging.registrations_clean
UNION ALL
SELECT 'Missing (left empty)',
       COUNT(*) FILTER (WHERE match_confidence_clean IS NULL)
FROM staging.registrations_clean;
