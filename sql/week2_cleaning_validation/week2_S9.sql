/* =====================================================================
   W2-Q30 (PART A): APPLICATION STATUS DISTRIBUTION
   ===================================================================== */
SELECT application_status,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_all
FROM clean.registration_analysis
GROUP BY application_status
ORDER BY registrations DESC;


/* =====================================================================
   W2-Q30 (PART B): COMPLETION STATUS DISTRIBUTION (ALL ROWS)
   ===================================================================== */
SELECT completion_status,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_all
FROM clean.registration_analysis
GROUP BY completion_status
ORDER BY registrations DESC;


/* =====================================================================
   W2-Q30 (PART C): OUTCOME RATES FOR ROWS THAT CARRY AN OUTCOME
   ===================================================================== */
WITH base AS (
    SELECT application_status, completion_status
    FROM clean.registration_analysis
    WHERE completion_status <> 'Not applicable'
)
SELECT COALESCE(application_status, 'Accepted + Enrolled') AS group_name,
       COUNT(*) AS rows_with_outcome,
       COUNT(*) FILTER (WHERE completion_status = 'Completed')   AS completed,
       COUNT(*) FILTER (WHERE completion_status = 'Dropped Out') AS dropped_out,
       COUNT(*) FILTER (WHERE completion_status = 'In Progress') AS in_progress,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')   / COUNT(*), 1) AS completed_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Dropped Out') / COUNT(*), 1) AS dropped_out_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'In Progress') / COUNT(*), 1) AS in_progress_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','Dropped Out')), 0), 1) AS completed_of_finished_pct
FROM base
GROUP BY ROLLUP (application_status)
ORDER BY group_name;


/* =====================================================================
   W2-Q31 (PART A): LEARNER AGE BANDS
   ===================================================================== */
WITH banded AS (
    SELECT CASE
               WHEN age IS NULL THEN 'Missing'
               WHEN age BETWEEN 17 AND 19 THEN '17 to 19'
               WHEN age BETWEEN 20 AND 22 THEN '20 to 22'
               WHEN age BETWEEN 23 AND 25 THEN '23 to 25'
               WHEN age BETWEEN 26 AND 28 THEN '26 to 28'
               WHEN age BETWEEN 29 AND 31 THEN '29 to 31'
               ELSE '32 to 35'
           END AS age_band,
           COALESCE(age, 99) AS sort_age
    FROM clean.learners
)
SELECT age_band,
       COUNT(*) AS learners,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_learners,
       ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) FILTER (WHERE age_band <> 'Missing') OVER (), 0), 1) AS pct_of_known_age
FROM banded
GROUP BY age_band
ORDER BY MIN(sort_age);


/* =====================================================================
   W2-Q31 (PART B): ACADEMIC MAJOR, GROUPED
   ===================================================================== */
SELECT academic_major_group,
       COUNT(*) AS learners,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_learners,
       COUNT(DISTINCT academic_major) AS stored_spellings,
       STRING_AGG(DISTINCT academic_major, ', ' ORDER BY academic_major) AS spellings_included
FROM clean.learners
GROUP BY academic_major_group
ORDER BY learners DESC, academic_major_group;


/* =====================================================================
   W2-Q31 (PART C): EX-COLLEGE FACULTY
   ===================================================================== */
SELECT ex_college_faculty,
       COUNT(*) AS learners,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_learners
FROM clean.learners
GROUP BY ex_college_faculty
ORDER BY learners DESC;


/* =====================================================================
   W2-Q31 (PART D): DOES EACH LEARNER FIELD VARY ENOUGH TO COMPARE?
   ===================================================================== */
SELECT 'base_institution' AS field,
       COUNT(DISTINCT base_institution) AS distinct_values,
       COUNT(*) FILTER (WHERE base_institution IS NULL) AS missing_rows,
       MIN(base_institution) AS example_value
FROM clean.learners
UNION ALL
SELECT 'ex_college_faculty', COUNT(DISTINCT ex_college_faculty),
       COUNT(*) FILTER (WHERE ex_college_faculty IS NULL), MIN(ex_college_faculty)
FROM clean.learners
UNION ALL
SELECT 'academic_major', COUNT(DISTINCT academic_major),
       COUNT(*) FILTER (WHERE academic_major IS NULL), MIN(academic_major)
FROM clean.learners
UNION ALL
SELECT 'academic_major_group', COUNT(DISTINCT academic_major_group),
       COUNT(*) FILTER (WHERE academic_major_group IS NULL), MIN(academic_major_group)
FROM clean.learners
UNION ALL
SELECT 'degree_level', COUNT(DISTINCT degree_level),
       COUNT(*) FILTER (WHERE degree_level IS NULL), MIN(degree_level)
FROM clean.learners;


/* =====================================================================
   W2-Q32 (PART A): HOW MANY PROGRAMS ARE THERE REALLY?
   ===================================================================== */
WITH per_name AS (
    SELECT program_name,
           COUNT(*) AS program_rows,
           COUNT(DISTINCT program_category) AS categories,
           COUNT(DISTINCT managing_organization) AS organizations,
           COUNT(DISTINCT host_country) AS host_countries,
           SUM(registration_count) AS registrations
    FROM clean.programs
    GROUP BY program_name
)
SELECT v.n, v.measure, v.value
FROM (
    SELECT COUNT(*) AS names,
           SUM(program_rows) AS total_rows,
           MIN(program_rows) AS fewest_rows,
           MAX(program_rows) AS most_rows,
           COUNT(*) FILTER (WHERE categories = 1) AS one_category,
           MIN(organizations) AS min_orgs,
           MIN(host_countries) AS min_hosts,
           COUNT(*) FILTER (WHERE registrations = 0) AS no_reg
    FROM per_name
) t
CROSS JOIN LATERAL (VALUES
    (1, 'Distinct program names',                         t.names),
    (2, 'Program rows in the programs table',             t.total_rows),
    (3, 'Fewest rows for one program name',               t.fewest_rows),
    (4, 'Most rows for one program name',                 t.most_rows),
    (5, 'Program names with exactly one category',        t.one_category),
    (6, 'Fewest managing organizations for any name',     t.min_orgs),
    (7, 'Fewest host countries for any name',             t.min_hosts),
    (8, 'Program names with no registration',             t.no_reg)
) AS v(n, measure, value)
ORDER BY v.n;


/* =====================================================================
   W2-Q32 (PART B): REGISTRATIONS AND OUTCOMES BY PROGRAM NAME
   ===================================================================== */
WITH base AS (
    SELECT p.program_key, p.program_name, p.program_category,
           r.enrollment_pk, r.completion_status
    FROM clean.programs p
    LEFT JOIN clean.registrations r ON r.program_key = p.program_key
)
SELECT RANK() OVER (ORDER BY COUNT(enrollment_pk) DESC) AS rank_by_registrations,
       program_name,
       MIN(program_category) AS program_category,
       COUNT(DISTINCT program_key) AS program_rows,
       COUNT(DISTINCT program_key) FILTER (WHERE enrollment_pk IS NULL) AS rows_without_registration,
       COUNT(enrollment_pk) AS registrations,
       COUNT(*) FILTER (WHERE completion_status = 'Completed')   AS completed,
       COUNT(*) FILTER (WHERE completion_status = 'Dropped Out') AS dropped_out,
       COUNT(*) FILTER (WHERE completion_status = 'In Progress') AS in_progress,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','Dropped Out')), 0), 1) AS completed_of_finished_pct
FROM base
GROUP BY program_name
ORDER BY registrations DESC, program_name;


/* =====================================================================
   W2-Q32 (PART C): PROGRAM CATEGORY, MANAGING ORGANIZATION, HOST COUNTRY
   ===================================================================== */
WITH base AS (
    SELECT p.program_key, p.program_category, p.managing_organization, p.host_country,
           r.enrollment_pk, r.completion_status
    FROM clean.programs p
    LEFT JOIN clean.registrations r ON r.program_key = p.program_key
),
long_form AS (
    SELECT 'program_category' AS dimension, program_category AS value, program_key, enrollment_pk, completion_status FROM base
    UNION ALL
    SELECT 'managing_organization', managing_organization, program_key, enrollment_pk, completion_status FROM base
    UNION ALL
    SELECT 'host_country', host_country, program_key, enrollment_pk, completion_status FROM base
)
SELECT dimension,
       value,
       COUNT(DISTINCT program_key) AS program_rows,
       COUNT(enrollment_pk) AS registrations,
       ROUND(1.0 * COUNT(enrollment_pk) / COUNT(DISTINCT program_key), 2) AS registrations_per_program_row,
       COUNT(*) FILTER (WHERE completion_status = 'Completed')   AS completed,
       COUNT(*) FILTER (WHERE completion_status = 'Dropped Out') AS dropped_out,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','Dropped Out')), 0), 1) AS completed_of_finished_pct
FROM long_form
GROUP BY dimension, value
ORDER BY dimension, registrations DESC, value;


/* =====================================================================
   W2-Q32 (PART D): NO OBSERVED ENROLLMENT OR MISSING DATA?
   ===================================================================== */
SELECT v.n, v.measure, v.value
FROM (
    SELECT COUNT(*) AS total_rows,
           COUNT(*) FILTER (WHERE has_registration) AS with_reg,
           COUNT(*) FILTER (WHERE NOT has_registration) AS no_reg,
           COUNT(*) FILTER (WHERE program_name IS NULL OR program_category IS NULL
                              OR managing_organization IS NULL OR host_country IS NULL
                              OR duration_weeks IS NULL OR funding_category IS NULL) AS missing_any,
           COUNT(*) FILTER (WHERE NOT has_registration
                              AND (program_name IS NULL OR program_category IS NULL
                                   OR managing_organization IS NULL OR host_country IS NULL
                                   OR duration_weeks IS NULL OR funding_category IS NULL)) AS both
    FROM clean.programs
) t
CROSS JOIN LATERAL (VALUES
    (1, 'Program rows',                                          t.total_rows),
    (2, 'Rows with at least one registration',                   t.with_reg),
    (3, 'Rows with no observed registration',                    t.no_reg),
    (4, 'Rows with a missing program field',                     t.missing_any),
    (5, 'Rows with no registration and a missing program field', t.both)
) AS v(n, measure, value)
ORDER BY v.n;


/* =====================================================================
   W2-Q33 (PART A): REGISTRATIONS AND APPLICATIONS BY MONTH
   ===================================================================== */
WITH signups AS (
    SELECT DATE_TRUNC('month', signup_date)::date AS month_start, COUNT(*) AS signups
    FROM clean.registration_analysis
    GROUP BY 1
),
applications AS (
    SELECT DATE_TRUNC('month', application_date)::date AS month_start, COUNT(*) AS applications
    FROM clean.registration_analysis
    GROUP BY 1
),
joined AS (
    SELECT COALESCE(s.month_start, a.month_start) AS month_start,
           COALESCE(s.signups, 0) AS signups,
           COALESCE(a.applications, 0) AS applications
    FROM signups s
    FULL JOIN applications a ON a.month_start = s.month_start
)
SELECT TO_CHAR(month_start, 'YYYY-MM') AS month,
       signups,
       CASE WHEN signups > 0 AND LAG(signups) OVER (ORDER BY month_start) > 0
                 AND month_start < DATE_TRUNC('month', (SELECT MAX(signup_date) FROM clean.registration_analysis))
            THEN signups - LAG(signups) OVER (ORDER BY month_start) END AS change_from_previous_month,
       SUM(signups) OVER (ORDER BY month_start) AS cumulative_signups,
       applications,
       CASE WHEN signups = 0 THEN 'No signups, applications only'
            WHEN month_start = DATE_TRUNC('month', (SELECT MAX(signup_date) FROM clean.registration_analysis))
                 THEN 'Partial month: signups end ' || (SELECT MAX(signup_date) FROM clean.registration_analysis)::text
            ELSE '' END AS note
FROM joined
ORDER BY month_start;


/* =====================================================================
   W2-Q33 (PART B): ACTIVITY AND LEAD TIME BY SIGNUP YEAR
   ===================================================================== */
SELECT EXTRACT(YEAR FROM signup_date)::int AS signup_year,
       COUNT(*) AS registrations,
       COUNT(DISTINCT DATE_TRUNC('month', signup_date)) AS months_with_signups,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT DATE_TRUNC('month', signup_date)), 0) AS average_per_month,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lead_time_days) AS median_lead_time_days,
       ROUND(AVG(lead_time_days), 1) AS mean_lead_time_days,
       COUNT(*) FILTER (WHERE lead_time_days < 0) AS application_before_signup,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','Dropped Out')), 0), 1) AS completed_of_finished_pct
FROM clean.registration_analysis
GROUP BY 1
ORDER BY 1;


/* =====================================================================
   W2-Q33 (PART C): LEAD TIME BANDS
   ===================================================================== */
WITH banded AS (
    SELECT lead_time_days, completion_status,
           CASE WHEN lead_time_days < 0      THEN '1. Application before signup'
                WHEN lead_time_days = 0      THEN '2. Same day'
                WHEN lead_time_days <= 7     THEN '3. 1 to 7 days'
                WHEN lead_time_days <= 14    THEN '4. 8 to 14 days'
                WHEN lead_time_days <= 30    THEN '5. 15 to 30 days'
                ELSE                              '6. 31 days or more'
           END AS lead_time_band
    FROM clean.registration_analysis
)
SELECT lead_time_band,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_registrations,
       MIN(lead_time_days) AS shortest_days,
       MAX(lead_time_days) AS longest_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','Dropped Out')), 0), 1) AS completed_of_finished_pct
FROM banded
GROUP BY lead_time_band
ORDER BY lead_time_band;
