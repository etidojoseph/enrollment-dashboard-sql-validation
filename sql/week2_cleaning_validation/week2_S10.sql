/* =====================================================================
   W2-Q34: BEFORE AND AFTER CLEANING
   ===================================================================== */
WITH cm AS (
    SELECT column_name,
           COUNT(*)                     AS stored_spellings,
           COUNT(DISTINCT clean_value)  AS clean_values,
           COUNT(DISTINCT group_value)  AS group_values
    FROM clean.category_map
    GROUP BY column_name
),
reg AS (
    SELECT COUNT(*) AS total,
           COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM learners_demographics l
                                          WHERE l.learner_pk = r.learner_fk)) AS learner_exact,
           COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM organization_programs p
                                          WHERE p.program_pk = r.program_fk)) AS program_exact,
           COUNT(DISTINCT learner_fk) AS raw_learner_ids,
           COUNT(DISTINCT program_fk) AS raw_program_ids,
           COUNT(*) FILTER (WHERE signup_date ~ '^\d{4}-\d{2}-\d{2}$')      AS signup_iso,
           COUNT(*) FILTER (WHERE application_date ~ '^\d{4}-\d{2}-\d{2}$') AS application_iso,
           COUNT(*) FILTER (WHERE match_confidence_pct ~ '^\d+(\.\d+)?$')   AS plain_numbers
    FROM registration_enrollments r
),
cr AS (
    SELECT COUNT(*) AS total,
           COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM clean.learners l
                                          WHERE l.learner_key = r.learner_key)) AS learner_match,
           COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM clean.programs p
                                          WHERE p.program_key = r.program_key)) AS program_match,
           COUNT(DISTINCT learner_key) AS clean_learner_keys,
           COUNT(DISTINCT program_key) AS clean_program_keys,
           COUNT(signup_date)          AS signup_dates,
           COUNT(application_date)     AS application_dates,
           COUNT(match_confidence_pct) AS numeric_match,
           COUNT(*) FILTER (WHERE lead_time_flag = 'Application before signup') AS flagged_lead
    FROM clean.registrations r
),
rs AS (
    SELECT COUNT(DISTINCT application_status)       AS raw_app,
           COUNT(DISTINCT completion_status)        AS raw_comp,
           COUNT(DISTINCT application_status_clean) AS clean_app,
           COUNT(DISTINCT completion_status_clean)  AS clean_comp
    FROM staging.registrations_clean
),
lr AS (
    SELECT COUNT(*) FILTER (WHERE age < 0) AS raw_negative_age,
           COUNT(*) FILTER (WHERE age IS NULL) AS raw_missing_age,
           COUNT(*) FILTER (WHERE gender IS NULL) AS raw_missing_gender,
           COUNT(*) FILTER (WHERE ex_college_faculty <> TRIM(ex_college_faculty))
         + COUNT(*) FILTER (WHERE home_country <> TRIM(home_country)) AS raw_padded
    FROM learners_demographics
),
cl AS (
    SELECT COUNT(*) FILTER (WHERE age < 0) AS clean_negative_age,
           COUNT(*) FILTER (WHERE age IS NULL) AS clean_missing_age,
           COUNT(*) FILTER (WHERE gender = 'Unknown') AS clean_unknown_gender,
           COUNT(*) FILTER (WHERE ex_college_faculty <> TRIM(ex_college_faculty))
         + COUNT(*) FILTER (WHERE home_country <> TRIM(home_country)) AS clean_padded
    FROM clean.learners
)
SELECT n, area, measure, before_cleaning, after_clean_value, after_group_value, what_caused_the_change
FROM (
    SELECT 1 AS n, 'Keys' AS area, 'Registrations whose learner ID matches a learner exactly (%)' AS measure,
           ROUND(100.0 * reg.learner_exact / reg.total, 1) AS before_cleaning,
           ROUND(100.0 * cr.learner_match / cr.total, 1) AS after_clean_value,
           NULL::numeric AS after_group_value,
           'IDs trimmed, upper cased, prefixes and suffixes removed (W2-Q8 to Q13)' AS what_caused_the_change
    FROM reg, cr
    UNION ALL
    SELECT 2, 'Keys', 'Registrations whose program ID matches a program exactly (%)',
           ROUND(100.0 * reg.program_exact / reg.total, 1),
           ROUND(100.0 * cr.program_match / cr.total, 1), NULL,
           'Same normalisation applied to program IDs (W2-Q8 to Q13)'
    FROM reg, cr
    UNION ALL
    SELECT 3, 'Keys', 'Distinct learner IDs in the registration table',
           reg.raw_learner_ids, cr.clean_learner_keys, NULL,
           'Spelling variants of the same ID counted once'
    FROM reg, cr
    UNION ALL
    SELECT 4, 'Keys', 'Distinct program IDs in the registration table',
           reg.raw_program_ids, cr.clean_program_keys, NULL,
           'Spelling variants of the same ID counted once'
    FROM reg, cr
    UNION ALL
    SELECT 5, 'Rows kept', 'Registration rows', reg.total, cr.total, NULL,
           'No row deleted'
    FROM reg, cr
    UNION ALL
    SELECT 6, 'Rows kept', 'Learner rows',
           (SELECT COUNT(*) FROM learners_demographics), (SELECT COUNT(*) FROM clean.learners), NULL,
           'No row deleted'
    UNION ALL
    SELECT 7, 'Rows kept', 'Program rows',
           (SELECT COUNT(*) FROM organization_programs), (SELECT COUNT(*) FROM clean.programs), NULL,
           'No row deleted'
    UNION ALL
    SELECT 8, 'Dates', 'Signup dates in standard YYYY-MM-DD form',
           reg.signup_iso, cr.signup_dates, NULL,
           'Three stored formats converted to real dates, slash dates read day first (W2-Q14, Q15)'
    FROM reg, cr
    UNION ALL
    SELECT 9, 'Dates', 'Application dates in standard YYYY-MM-DD form',
           reg.application_iso, cr.application_dates, NULL,
           'Two stored formats converted to real dates (W2-Q14, Q15)'
    FROM reg, cr
    UNION ALL
    SELECT 10, 'Status', 'Application status spellings', rs.raw_app, rs.clean_app, NULL,
           'Letter case unified (W2-Q19)'
    FROM rs
    UNION ALL
    SELECT 11, 'Status', 'Completion status spellings', rs.raw_comp, rs.clean_comp, NULL,
           'Letter case unified, N/A kept as Not applicable (W2-Q19)'
    FROM rs
    UNION ALL
    SELECT 12, 'Match confidence', 'Values usable as numbers', reg.plain_numbers, cr.numeric_match, NULL,
           'Percent signs removed and text converted to a number, missing left empty (W2-Q23)'
    FROM reg, cr
    UNION ALL
    SELECT 13, 'Categories', 'Gender values', stored_spellings, clean_values, group_values,
           'Letter case unified. F and M read as Female and Male in the group column (W2-Q21)'
    FROM cm WHERE column_name = 'gender'
    UNION ALL
    SELECT 14, 'Categories', 'Home country values', stored_spellings, clean_values, group_values,
           'Case and spaces unified. Country codes read as names in the group column (W2-Q21)'
    FROM cm WHERE column_name = 'home_country'
    UNION ALL
    SELECT 15, 'Categories', 'Academic major values', stored_spellings, clean_values, group_values,
           'Case unified. CS, IT and Business Admin read as the full names in the group column (W2-Q21)'
    FROM cm WHERE column_name = 'academic_major'
    UNION ALL
    SELECT 16, 'Categories', 'Degree level values', stored_spellings, clean_values, group_values,
           'Letter case unified. B.Sc. and M.Sc. kept separate (W2-Q21)'
    FROM cm WHERE column_name = 'degree_level'
    UNION ALL
    SELECT 17, 'Categories', 'Ex-college faculty values', stored_spellings, clean_values, group_values,
           'Extra spaces trimmed (W2-Q21)'
    FROM cm WHERE column_name = 'ex_college_faculty'
    UNION ALL
    SELECT 18, 'Categories', 'Funding category values', stored_spellings, clean_values, group_values,
           'Letter case unified. PARTIAL read as Partial Scholarship in the group column (W2-Q21)'
    FROM cm WHERE column_name = 'funding_category'
    UNION ALL
    SELECT 19, 'Categories', 'Faculty and country values with extra spaces',
           lr.raw_padded, cl.clean_padded, NULL,
           'Extra spaces trimmed (W2-Q21)'
    FROM lr, cl
    UNION ALL
    SELECT 20, 'Learners', 'Negative ages (-4)', lr.raw_negative_age, cl.clean_negative_age, NULL,
           'Set to empty and flagged, not guessed (W2-Q22)'
    FROM lr, cl
    UNION ALL
    SELECT 21, 'Learners', 'Empty ages', lr.raw_missing_age, cl.clean_missing_age, NULL,
           'Missing ages left empty. The change is the negative ages that were set to empty (W2-Q22)'
    FROM lr, cl
    UNION ALL
    SELECT 22, 'Learners', 'Missing gender labelled Unknown', lr.raw_missing_gender, cl.clean_unknown_gender, NULL,
           'Raw NULL left unchanged. The label exists only in the clean table (W2-Q22)'
    FROM lr, cl
    UNION ALL
    SELECT 23, 'Lead time', 'Negative lead times (-2)',
           (SELECT COUNT(*) FROM registration_enrollments WHERE lead_time_days < 0),
           cr.flagged_lead, NULL,
           'Kept, not treated as errors, and flagged (W2-Q16, Q17)'
    FROM cr
) comparison
ORDER BY n;


/* =====================================================================
   W2-Q35: VALIDATION OF THE CLEANED DATASET (seven checks)
   Part A: one result row per check. Part B: the discrepancies explained.
   ===================================================================== */

/* ---------- Part A: the seven checks ---------- */
WITH current_raw AS (
    SELECT 'registration_enrollments' AS table_name, COUNT(*) AS row_count,
           md5(string_agg(t::text, '|' ORDER BY t::text)) AS fingerprint
    FROM registration_enrollments t
    UNION ALL
    SELECT 'learners_demographics', COUNT(*), md5(string_agg(t::text, '|' ORDER BY t::text))
    FROM learners_demographics t
    UNION ALL
    SELECT 'organization_programs', COUNT(*), md5(string_agg(t::text, '|' ORDER BY t::text))
    FROM organization_programs t
),
c1 AS (   -- record counts: raw, cleaned, integrated
    SELECT (CASE WHEN (SELECT COUNT(*) FROM registration_enrollments) <> (SELECT COUNT(*) FROM clean.registrations) THEN 1 ELSE 0 END)
         + (CASE WHEN (SELECT COUNT(*) FROM learners_demographics)    <> (SELECT COUNT(*) FROM clean.learners)      THEN 1 ELSE 0 END)
         + (CASE WHEN (SELECT COUNT(*) FROM organization_programs)    <> (SELECT COUNT(*) FROM clean.programs)      THEN 1 ELSE 0 END)
         + (CASE WHEN (SELECT COUNT(*) FROM clean.registrations)      <> (SELECT COUNT(*) FROM clean.registration_analysis) THEN 1 ELSE 0 END) AS violations,
           'registrations ' || (SELECT COUNT(*) FROM registration_enrollments) || ' raw / ' || (SELECT COUNT(*) FROM clean.registrations) || ' clean / ' || (SELECT COUNT(*) FROM clean.registration_analysis) || ' integrated; '
        || 'learners ' || (SELECT COUNT(*) FROM learners_demographics) || ' / ' || (SELECT COUNT(*) FROM clean.learners) || '; '
        || 'programs ' || (SELECT COUNT(*) FROM organization_programs) || ' / ' || (SELECT COUNT(*) FROM clean.programs) AS evidence
),
c2 AS (   -- key fields: missing, duplicated or unmatched
    SELECT (SELECT COUNT(*) FILTER (WHERE enrollment_pk IS NULL OR learner_key IS NULL OR program_key IS NULL) FROM clean.registrations)
         + (SELECT COUNT(*) FILTER (WHERE learner_key IS NULL) FROM clean.learners)
         + (SELECT COUNT(*) FILTER (WHERE program_key IS NULL) FROM clean.programs)
         + (SELECT COUNT(*) - COUNT(DISTINCT enrollment_pk) FROM clean.registrations)
         + (SELECT COUNT(*) - COUNT(DISTINCT learner_key)   FROM clean.learners)
         + (SELECT COUNT(*) - COUNT(DISTINCT program_key)   FROM clean.programs)
         + (SELECT COUNT(*) FROM clean.registrations r WHERE NOT EXISTS (SELECT 1 FROM clean.learners l WHERE l.learner_key = r.learner_key))
         + (SELECT COUNT(*) FROM clean.registrations r WHERE NOT EXISTS (SELECT 1 FROM clean.programs p WHERE p.program_key = r.program_key)) AS violations,
           'expected blanks kept: age missing ' || (SELECT COUNT(*) FROM clean.learners WHERE age IS NULL)
        || ', gender Unknown ' || (SELECT COUNT(*) FROM clean.learners WHERE gender_group = 'Unknown') AS evidence
),
c3 AS (   -- join logic: no lost, added or duplicated registrations
    SELECT (SELECT COUNT(*) FROM clean.registrations) - COUNT(*) + (COUNT(*) - COUNT(DISTINCT enrollment_pk)) AS violations,
           'view rows ' || COUNT(*) || ', distinct enrollment IDs ' || COUNT(DISTINCT enrollment_pk) AS evidence
    FROM clean.registration_analysis
),
c4 AS (   -- standardised categories follow the documented rules
    SELECT (SELECT COUNT(*) FROM clean.learners WHERE gender_group NOT IN ('Female','Male','Other','Unknown'))
         + (SELECT COUNT(*) FROM clean.programs WHERE funding_group NOT IN ('Fully Funded','Partial Scholarship','Self-Funded'))
         + (SELECT COUNT(*) FROM clean.learners WHERE home_country_group IN ('CAN','EGY','DEU','GHA','IND','KEN','NGA','RWA','ZAF','UK','USA'))
         + (SELECT COUNT(*) FROM clean.learners WHERE UPPER(academic_major_group) IN ('CS','COMP SCI','IT','BUSINESS ADMIN'))
         + (SELECT COUNT(*) FROM (SELECT 'gender' c, gender v FROM learners_demographics UNION ALL SELECT 'home_country', home_country FROM learners_demographics
                                  UNION ALL SELECT 'ex_college_faculty', ex_college_faculty FROM learners_demographics UNION ALL SELECT 'academic_major', academic_major FROM learners_demographics
                                  UNION ALL SELECT 'degree_level', degree_level FROM learners_demographics UNION ALL SELECT 'funding_category', funding_category FROM organization_programs) s
            WHERE v IS NOT NULL AND NOT EXISTS (SELECT 1 FROM clean.category_map m WHERE m.column_name = s.c AND m.stored_value = s.v))
         + (SELECT SUM(a - b) FROM (
                SELECT COUNT(DISTINCT gender) a, COUNT(DISTINCT UPPER(TRIM(gender))) b FROM clean.learners
                UNION ALL SELECT COUNT(DISTINCT home_country), COUNT(DISTINCT UPPER(TRIM(home_country))) FROM clean.learners
                UNION ALL SELECT COUNT(DISTINCT ex_college_faculty), COUNT(DISTINCT UPPER(TRIM(ex_college_faculty))) FROM clean.learners
                UNION ALL SELECT COUNT(DISTINCT academic_major), COUNT(DISTINCT UPPER(TRIM(academic_major))) FROM clean.learners
                UNION ALL SELECT COUNT(DISTINCT degree_level), COUNT(DISTINCT UPPER(TRIM(degree_level))) FROM clean.learners
                UNION ALL SELECT COUNT(DISTINCT funding_category), COUNT(DISTINCT UPPER(TRIM(funding_category))) FROM clean.programs
                UNION ALL SELECT COUNT(DISTINCT application_status), COUNT(DISTINCT UPPER(TRIM(application_status))) FROM clean.registrations
                UNION ALL SELECT COUNT(DISTINCT completion_status), COUNT(DISTINCT UPPER(TRIM(completion_status))) FROM clean.registrations) z) AS violations,
           'group values: gender ' || (SELECT COUNT(DISTINCT gender_group) FROM clean.learners)
        || ', country ' || (SELECT COUNT(DISTINCT home_country_group) FROM clean.learners)
        || ', major ' || (SELECT COUNT(DISTINCT academic_major_group) FROM clean.learners)
        || ', funding ' || (SELECT COUNT(DISTINCT funding_group) FROM clean.programs) AS evidence
),
c5 AS (   -- dates and the derived lead time
    SELECT COUNT(*) FILTER (WHERE signup_date IS NULL OR application_date IS NULL)
         + COUNT(*) FILTER (WHERE lead_time_days <> application_date - signup_date)
         + COUNT(*) FILTER (WHERE (lead_time_days < 0) <> (lead_time_flag = 'Application before signup')) AS violations,
           'signup ' || MIN(signup_date) || ' to ' || MAX(signup_date)
        || '; negative lead times kept and flagged: ' || COUNT(*) FILTER (WHERE lead_time_days < 0) AS evidence
    FROM clean.registrations
),
c6 AS (   -- reproducibility: re-run cleaning from raw and compare with the stored tables
    SELECT (SELECT COUNT(*) FROM (
               (SELECT enrollment_pk, learner_key, program_key, signup_date, application_date, lead_time_days, lead_time_flag, application_status, completion_status, completed_without_outcome_flag, match_confidence_pct FROM clean.registrations
                EXCEPT SELECT enrollment_pk, learner_key, program_key, signup_date_clean, application_date_clean, lead_time_days, lead_time_flag, application_status_clean, completion_status_clean, completed_without_outcome_flag, match_confidence_clean FROM staging.registrations_clean)
               UNION ALL
               (SELECT enrollment_pk, learner_key, program_key, signup_date_clean, application_date_clean, lead_time_days, lead_time_flag, application_status_clean, completion_status_clean, completed_without_outcome_flag, match_confidence_clean FROM staging.registrations_clean
                EXCEPT SELECT enrollment_pk, learner_key, program_key, signup_date, application_date, lead_time_days, lead_time_flag, application_status, completion_status, completed_without_outcome_flag, match_confidence_pct FROM clean.registrations)) x)
         + (SELECT COUNT(*) FROM (
               (SELECT learner_key, age, age_flag, gender, gender_group, home_country, home_country_group, ex_college_faculty, academic_major, academic_major_group, degree_level FROM clean.learners
                EXCEPT SELECT learner_key, age_clean, age_flag, gender_clean, gender_group, home_country_clean, home_country_group, ex_college_faculty_clean, academic_major_clean, academic_major_group, degree_level_clean FROM staging.learners_clean)
               UNION ALL
               (SELECT learner_key, age_clean, age_flag, gender_clean, gender_group, home_country_clean, home_country_group, ex_college_faculty_clean, academic_major_clean, academic_major_group, degree_level_clean FROM staging.learners_clean
                EXCEPT SELECT learner_key, age, age_flag, gender, gender_group, home_country, home_country_group, ex_college_faculty, academic_major, academic_major_group, degree_level FROM clean.learners)) y)
         + (SELECT COUNT(*) FROM (
               (SELECT program_key, funding_category, funding_group FROM clean.programs
                EXCEPT SELECT program_key, funding_category_clean, funding_group FROM staging.programs_clean)
               UNION ALL
               (SELECT program_key, funding_category_clean, funding_group FROM staging.programs_clean
                EXCEPT SELECT program_key, funding_category, funding_group FROM clean.programs)) w)
         + (SELECT COUNT(*) FILTER (WHERE c.row_count <> b.row_count OR c.fingerprint <> b.fingerprint)
            FROM current_raw c JOIN staging.raw_baseline b ON b.table_name = c.table_name) AS violations,
           'cleaning logic re-run from raw and compared row by row; raw tables compared with the Week 2 baseline' AS evidence
),
c7 AS (   -- every raw to clean difference is explained by a documented rule
    SELECT (SELECT COUNT(*) FROM clean.learners l JOIN learners_demographics d ON d.learner_pk = l.learner_pk
            WHERE d.age IS DISTINCT FROM l.age AND NOT (d.age < 0 AND l.age IS NULL))
         + (SELECT COUNT(*) FROM clean.registrations r JOIN registration_enrollments d ON d.enrollment_pk = r.enrollment_pk
            WHERE d.lead_time_days IS DISTINCT FROM r.lead_time_days)
         + (SELECT COUNT(*) FROM clean.registrations r JOIN registration_enrollments d ON d.enrollment_pk = r.enrollment_pk
            WHERE UPPER(TRIM(d.application_status)) IS DISTINCT FROM UPPER(TRIM(r.application_status))
               OR (UPPER(TRIM(d.completion_status)) IS DISTINCT FROM UPPER(TRIM(r.completion_status))
                   AND NOT (UPPER(TRIM(d.completion_status)) = 'N/A' AND r.completion_status = 'Not applicable')))
         + (SELECT COUNT(*) FROM clean.learners l JOIN learners_demographics d ON d.learner_pk = l.learner_pk
            WHERE (d.gender IS NOT NULL AND UPPER(TRIM(d.gender)) <> UPPER(TRIM(l.gender)))
               OR UPPER(TRIM(d.home_country)) <> UPPER(TRIM(l.home_country))
               OR UPPER(TRIM(d.ex_college_faculty)) <> UPPER(TRIM(l.ex_college_faculty))
               OR UPPER(TRIM(d.academic_major)) <> UPPER(TRIM(l.academic_major))
               OR UPPER(TRIM(d.degree_level)) <> UPPER(TRIM(l.degree_level))) AS violations,
           'changes outside the documented rules; the documented ones are listed in Part B' AS evidence
)
SELECT n, check_name, what_is_counted, expected, actual,
       CASE WHEN actual = expected THEN 'PASS' ELSE 'FAIL' END AS result, evidence
FROM (
    SELECT 1 AS n, 'Record counts across raw, cleaned and integrated' AS check_name,
           'Table pairs where the counts differ' AS what_is_counted, 0 AS expected, violations AS actual, evidence FROM c1
    UNION ALL SELECT 2, 'Key fields: missing, duplicated or unmatched values',
           'Empty keys, duplicate keys, registrations with no learner or program', 0, violations, evidence FROM c2
    UNION ALL SELECT 3, 'Join logic adds no duplication',
           'Registrations lost, added or duplicated in the integrated view', 0, violations, evidence FROM c3
    UNION ALL SELECT 4, 'Standardised categories follow the documented rules',
           'Values breaking a group rule, unmapped raw values, case or spacing variants', 0, violations, evidence FROM c4
    UNION ALL SELECT 5, 'Date conversions and lead time are consistent',
           'Empty dates, lead time not equal to application minus signup, wrong flags', 0, violations, evidence FROM c5
    UNION ALL SELECT 6, 'Results are reproducible on re-run',
           'Rows that differ when cleaning is re-run, plus raw tables changed since baseline', 0, violations, evidence FROM c6
    UNION ALL SELECT 7, 'Raw to clean differences are explained',
           'Differences not covered by a documented rule', 0, violations, evidence FROM c7
) validation
ORDER BY n;


/* ---------- Part B: the documented discrepancies between raw and clean ---------- */
SELECT n, field, raw_state, clean_state, rows_affected, reason
FROM (
    SELECT 1 AS n, 'learners.age' AS field, 'Negative age' AS raw_state, 'NULL, flagged' AS clean_state,
           (SELECT COUNT(*) FROM learners_demographics WHERE age < 0) AS rows_affected,
           'An age below zero is not possible, so it was not kept as a value' AS reason
    UNION ALL SELECT 2, 'learners.age', 'Missing', 'Missing (unchanged)',
           (SELECT COUNT(*) FROM learners_demographics WHERE age IS NULL), 'No age was invented'
    UNION ALL SELECT 3, 'learners.gender', 'Blank', 'Unknown',
           (SELECT COUNT(*) FROM learners_demographics WHERE gender IS NULL), 'Kept as a visible group instead of dropping the learner'
    UNION ALL SELECT 4, 'learners.gender', 'F or M (any case)', 'Female or Male in gender_group',
           (SELECT COUNT(*) FROM clean.learners WHERE gender <> gender_group AND gender <> 'Unknown'), 'Team assumption, original kept in the clean value column'
    UNION ALL SELECT 5, 'learners.home_country', 'Country code', 'Country name in home_country_group',
           (SELECT COUNT(*) FROM clean.learners WHERE home_country <> home_country_group), 'Team assumption, codes map to one country each'
    UNION ALL SELECT 6, 'learners.academic_major', 'Abbreviation', 'Full name in academic_major_group',
           (SELECT COUNT(*) FROM clean.learners WHERE academic_major <> academic_major_group), 'Team assumption, original kept in the clean value column'
    UNION ALL SELECT 7, 'programs.funding_category', 'PARTIAL', 'Partial Scholarship in funding_group',
           (SELECT COUNT(*) FROM clean.programs WHERE funding_category <> funding_group), 'Team assumption, original kept in the clean value column'
    UNION ALL SELECT 8, 'learners categories (5 fields)', 'Different letter case or spaces', 'One spelling per value',
           (SELECT COUNT(*) FROM clean.learners l JOIN learners_demographics d ON d.learner_pk = l.learner_pk
            WHERE (d.gender IS NOT NULL AND d.gender <> l.gender) OR d.home_country <> l.home_country OR d.ex_college_faculty <> l.ex_college_faculty
               OR d.academic_major <> l.academic_major OR d.degree_level <> l.degree_level), 'Learners with at least one field changed in case or spacing only'
    UNION ALL SELECT 9, 'registrations dates', 'Not in yyyy-mm-dd form', 'Real date',
           (SELECT COUNT(*) FROM registration_enrollments WHERE signup_date !~ '^\d{4}-\d{2}-\d{2}$' OR application_date !~ '^\d{4}-\d{2}-\d{2}$'),
           'Converted using the format detected for each value, never guessed'
    UNION ALL SELECT 10, 'registrations.lead_time_days', 'Negative value', 'Kept and flagged',
           (SELECT COUNT(*) FROM clean.registrations WHERE lead_time_flag = 'Application before signup'), 'Not treated as an error without confirmation from Excelerate'
    UNION ALL SELECT 11, 'registrations.completion_status', 'Completed with no outcome', 'Kept and flagged',
           (SELECT COUNT(*) FROM clean.registrations WHERE completed_without_outcome_flag), 'Meaning is an open question for Excelerate'
    UNION ALL SELECT 12, 'registrations.completion_status', 'N/A', 'Not applicable',
           (SELECT COUNT(*) FROM clean.registrations WHERE completion_status = 'Not applicable'), 'Spelled out for readability, kept as its own value and not treated as missing'
    UNION ALL SELECT 13, 'registrations.match_confidence_pct', 'Text with symbols or other format', 'Number',
           (SELECT COUNT(*) FROM registration_enrollments WHERE match_confidence_pct !~ '^\d+(\.\d+)?$'), 'Converted to a plain number, original value unchanged in raw'
) d
ORDER BY n;
