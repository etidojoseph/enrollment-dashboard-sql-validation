/* =====================================================================
   WEEK 2, STAGE S5: LEAD TIME AND STATUSES
   File    : week2_S5.sql
   Raw data: Not changed. Views and queries only read.
   ===================================================================== */


/* =====================================================================
   W2-Q17 (PART A): ADD A LEAD TIME FLAG
   Purpose : Mark each registration by the sign of its lead time, so the
             -2 rows can be included or excluded in analysis by choice.
   Rule    : Nothing is corrected or removed. The flag only labels rows.
   Run     : Once. It creates a view, so it is safe to run again.
   ===================================================================== */
CREATE OR REPLACE VIEW staging.registrations_flagged AS
SELECT d.*,
       CASE WHEN d.lead_time_days < 0 THEN 'Application before signup'
            WHEN d.lead_time_days = 0 THEN 'Same day'
            WHEN d.lead_time_days > 0 THEN 'Application after signup'
            ELSE 'Unknown' END AS lead_time_flag
FROM staging.registrations_dated d;


/* =====================================================================
   W2-Q17 (PART B): HOW MANY ROWS IN EACH FLAG?
   ===================================================================== */
SELECT lead_time_flag,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_registrations
FROM staging.registrations_flagged
GROUP BY lead_time_flag
ORDER BY MIN(lead_time_days);


/* =====================================================================
   W2-Q17 (PART C): LEAD TIME STATISTICS WITH AND WITHOUT THE -2 ROWS
   Question: Does keeping the -2 rows change the lead time summary?
   Method  : Same statistics twice. The second block leaves out the rows
             flagged 'Application before signup'.
   Note    : PERCENTILE_CONT(0.5) is the median (middle value).
   ===================================================================== */
SELECT 'All rows (including -2)' AS group_name,
       COUNT(lead_time_days) AS rows_used,
       MIN(lead_time_days) AS min_days,
       MAX(lead_time_days) AS max_days,
       ROUND(AVG(lead_time_days), 2) AS mean_days,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lead_time_days) AS median_days
FROM staging.registrations_flagged
UNION ALL
SELECT 'Excluding rows before signup (-2)',
       COUNT(lead_time_days), MIN(lead_time_days), MAX(lead_time_days),
       ROUND(AVG(lead_time_days), 2),
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lead_time_days)
FROM staging.registrations_flagged
WHERE lead_time_flag <> 'Application before signup';


/* =====================================================================
   W2-Q18: EVERY SPELLING OF THE TWO STATUS COLUMNS
   Question: Which spellings exist in application_status and
             completion_status, and which differ only by letter case or
             spaces?
   Method  : Count registrations for each stored value. The value is shown
             inside square brackets so leading or trailing spaces are
             visible. The last-but-one column shows the value after TRIM and
             UPPER. Values with the same text there differ only by case or
             spacing.
   Rule    : This query only lists. Nothing is changed. Only case and
             spacing differences will be standardised later. Values that
             differ in meaning are kept apart.
   ===================================================================== */
SELECT 'application_status' AS column_name,
       '[' || application_status || ']' AS stored_value,
       LENGTH(application_status) AS characters,
       UPPER(TRIM(application_status)) AS same_when_trimmed_and_upper,
       COUNT(*) AS registrations
FROM registration_enrollments
GROUP BY application_status
UNION ALL
SELECT 'completion_status',
       '[' || completion_status || ']',
       LENGTH(completion_status),
       UPPER(TRIM(completion_status)),
       COUNT(*)
FROM registration_enrollments
GROUP BY completion_status
ORDER BY column_name, same_when_trimmed_and_upper, stored_value;


/* =====================================================================
   W2-Q19 (PART A): BUILD STANDARDISED STATUS COLUMNS
   Purpose : Give each status one consistent spelling, and flag the
             registrations whose application status is Completed but whose
             completion status is N/A.
   Rules   : Only letter case and spacing are unified. Each stored value
             is listed by name, so values that only look similar are never
             merged by accident. Any value not on the list becomes
             'Unrecognised' (so a surprise would be visible).
             N/A is kept as its own value, shown as 'Not applicable'. We do
             not know whether it means not relevant or not recorded.
   Flag    : completed_without_outcome_flag is TRUE for the rows where
             application status is Completed and completion status is N/A.
             They are flagged, not corrected.
   Raw data: Not changed. The original columns stay in the view.
   ===================================================================== */
CREATE OR REPLACE VIEW staging.registrations_standardised AS
SELECT f.*,
       CASE UPPER(TRIM(f.application_status))
         WHEN 'ACCEPTED'  THEN 'Accepted'
         WHEN 'APPLIED'   THEN 'Applied'
         WHEN 'COMPLETED' THEN 'Completed'
         WHEN 'ENROLLED'  THEN 'Enrolled'
         WHEN 'PENDING'   THEN 'Pending'
         WHEN 'REJECTED'  THEN 'Rejected'
         WHEN 'WITHDRAWN' THEN 'Withdrawn'
         ELSE 'Unrecognised' END AS application_status_clean,
       CASE UPPER(TRIM(f.completion_status))
         WHEN 'COMPLETED'   THEN 'Completed'
         WHEN 'DROPPED OUT' THEN 'Dropped Out'
         WHEN 'IN PROGRESS' THEN 'In Progress'
         WHEN 'N/A'         THEN 'Not applicable'
         ELSE 'Unrecognised' END AS completion_status_clean,
       (UPPER(TRIM(f.application_status)) = 'COMPLETED'
        AND UPPER(TRIM(f.completion_status)) = 'N/A') AS completed_without_outcome_flag
FROM staging.registrations_flagged f;


/* =====================================================================
   W2-Q19 (PART B): CHECK THE STATUS STANDARDISATION
   Question: Which stored spellings were combined into each clean value,
             and do the counts still add up?
   Method  : Count registrations per clean value. STRING_AGG lists the
             stored spellings that were combined into it.
   ===================================================================== */
SELECT 'application_status' AS column_name,
       application_status_clean AS clean_value,
       COUNT(*) AS registrations,
       STRING_AGG(DISTINCT application_status, ' + ' ORDER BY application_status) AS stored_spellings_combined
FROM staging.registrations_standardised
GROUP BY application_status_clean
UNION ALL
SELECT 'completion_status',
       completion_status_clean,
       COUNT(*),
       STRING_AGG(DISTINCT completion_status, ' + ' ORDER BY completion_status)
FROM staging.registrations_standardised
GROUP BY completion_status_clean
ORDER BY column_name, clean_value;


/* =====================================================================
   W2-Q19 (PART C): SAFETY COUNTS AND THE FLAGGED ROWS
   Question: Did any value go unrecognised, and how many rows carry the
             Completed-without-outcome flag?
   ===================================================================== */
SELECT 'Total registrations' AS measure, COUNT(*) AS value
FROM staging.registrations_standardised
UNION ALL
SELECT 'Unrecognised application status',
       COUNT(*) FILTER (WHERE application_status_clean = 'Unrecognised')
FROM staging.registrations_standardised
UNION ALL
SELECT 'Unrecognised completion status',
       COUNT(*) FILTER (WHERE completion_status_clean = 'Unrecognised')
FROM staging.registrations_standardised
UNION ALL
SELECT 'Application Completed but completion Not applicable (flagged)',
       COUNT(*) FILTER (WHERE completed_without_outcome_flag)
FROM staging.registrations_standardised;
