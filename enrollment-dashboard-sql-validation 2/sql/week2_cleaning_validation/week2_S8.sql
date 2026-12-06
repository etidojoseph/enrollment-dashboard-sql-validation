/* =====================================================================
   WEEK 2, STAGE S8: POST-CLEANING EXPLORATORY ANALYSIS
   File    : week2_S8.sql
   Raw data: Not changed. Queries only read.
   Reads   : clean.registration_analysis (one row per registration, with
             learner and program fields), built in W2-Q26.
   Purpose : Describe the cleaned data, so the report can show what the
             cleaning changed and what the Week 3 dashboard can use.
   ===================================================================== */


/* =====================================================================
   W2-Q29 (PART A): OVERALL PROFILE OF THE CLEANED DATA
   Question: How large is the cleaned analysis table, what period does it
             cover, and how do lead time, match confidence and age look?
   Method  : One row per measure. Lead time is shown for all rows and
             without the -2 rows, because -2 is kept but flagged.
   Note    : Match confidence is now numeric, so it can be averaged.
             Missing values are ignored by MIN, MAX, AVG and the median.
   ===================================================================== */
SELECT 1 AS n, 'Registrations' AS measure, COUNT(*)::text AS value
FROM clean.registration_analysis
UNION ALL
SELECT 2, 'Learners with a registration', COUNT(DISTINCT learner_key)::text
FROM clean.registration_analysis
UNION ALL
SELECT 3, 'Programs with a registration', COUNT(DISTINCT program_key)::text
FROM clean.registration_analysis
UNION ALL
SELECT 4, 'Signup dates, earliest and latest',
       MIN(signup_date) || ' to ' || MAX(signup_date)
FROM clean.registration_analysis
UNION ALL
SELECT 5, 'Application dates, earliest and latest',
       MIN(application_date) || ' to ' || MAX(application_date)
FROM clean.registration_analysis
UNION ALL
SELECT 6, 'Lead time, all rows: mean and median (days)',
       ROUND(AVG(lead_time_days), 1) || ' and '
       || PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lead_time_days)
FROM clean.registration_analysis
UNION ALL
SELECT 7, 'Lead time, without the -2 rows: mean and median (days)',
       ROUND(AVG(lead_time_days), 1) || ' and '
       || PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lead_time_days)
FROM clean.registration_analysis
WHERE lead_time_flag <> 'Application before signup'
UNION ALL
SELECT 8, 'Match confidence: lowest, highest, mean',
       MIN(match_confidence_pct) || ', ' || MAX(match_confidence_pct)
       || ', ' || ROUND(AVG(match_confidence_pct), 1)
FROM clean.registration_analysis
UNION ALL
SELECT 9, 'Registrations with no match confidence',
       COUNT(*) FILTER (WHERE match_confidence_pct IS NULL)::text
FROM clean.registration_analysis
UNION ALL
SELECT 10, 'Age (clean): lowest, highest, mean',
       MIN(age) || ', ' || MAX(age) || ', ' || ROUND(AVG(age), 1)
FROM clean.registration_analysis
ORDER BY n;


/* =====================================================================
   W2-Q29 (PART B): WHO REGISTERS? GENDER, FUNDING AND DEGREE LEVEL
   Question: How are registrations spread across the cleaned categories?
   Method  : Stack three category columns with UNION ALL. The share is
             out of all registrations.
   Note    : gender_group and funding_group hold the team assumptions
             (F and M read as Female and Male, PARTIAL read as Partial
             Scholarship). Degree level is the clean value.
   ===================================================================== */
SELECT 'gender_group' AS category, gender_group AS value,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY 'gender_group'), 1) AS pct
FROM clean.registration_analysis
GROUP BY gender_group
UNION ALL
SELECT 'funding_group', funding_group, COUNT(*),
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY 'funding_group'), 1)
FROM clean.registration_analysis
GROUP BY funding_group
UNION ALL
SELECT 'degree_level', degree_level, COUNT(*),
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY 'degree_level'), 1)
FROM clean.registration_analysis
GROUP BY degree_level
ORDER BY category, registrations DESC;


/* =====================================================================
   W2-Q29 (PART C): WHERE AND WHAT? HOME COUNTRY AND PROGRAM CATEGORY
   Question: Which home countries and program categories have the most
             registrations?
   Method  : Rank each column with ROW_NUMBER and keep the top five.
   Note    : home_country_group is used, so a country written as a code
             (for example EGY) and as a name (Egypt) counts as one country.
   ===================================================================== */
WITH counted AS (
    SELECT 'home_country_group' AS category, home_country_group AS value, COUNT(*) AS registrations
    FROM clean.registration_analysis
    GROUP BY home_country_group
    UNION ALL
    SELECT 'program_category', program_category, COUNT(*)
    FROM clean.registration_analysis
    GROUP BY program_category
), ranked AS (
    SELECT category, value, registrations,
           ROW_NUMBER() OVER (PARTITION BY category ORDER BY registrations DESC, value) AS position,
           ROUND(100.0 * registrations / SUM(registrations) OVER (PARTITION BY category), 1) AS pct
    FROM counted
)
SELECT category, position, value, registrations, pct
FROM ranked
WHERE position <= 5
ORDER BY category, position;
