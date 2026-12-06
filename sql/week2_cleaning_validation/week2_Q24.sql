/* =====================================================================
   WEEK 2, STAGE S6B: STATUS DISTRIBUTION AND FIELD DEFINITIONS
   File    : week2_Q24.sql
   Raw data: Not changed. Queries only read.
   Reads   : staging.registrations_clean (built in W2-Q19 and W2-Q23)
   ===================================================================== */


/* =====================================================================
   W2-Q24 (PART A): HOW ARE RECORDS SPREAD ACROSS APPLICATION STATUS
                    AND COMPLETION STATUS?
   Purpose : Show every combination of the two status fields, so any
             combination that does not make sense can be seen.
   Method  : Count registrations for each pair of cleaned statuses.
             pct_of_application_status is the share inside that
             application status (each application status adds up to 100).
   Note    : Nothing is changed or removed. This is a read only check.
   ===================================================================== */
SELECT application_status_clean AS application_status,
       completion_status_clean  AS completion_status,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*)
             / SUM(COUNT(*)) OVER (PARTITION BY application_status_clean), 1)
             AS pct_of_application_status,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)
             AS pct_of_all_registrations
FROM staging.registrations_clean
GROUP BY application_status_clean, completion_status_clean
ORDER BY application_status_clean, completion_status_clean;


/* =====================================================================
   W2-Q24 (PART B): TOTALS FOR EACH STATUS FIELD ON ITS OWN
   Question: How many registrations sit in each application status and in
             each completion status?
   Method  : Stack the two fields with UNION ALL and count each value.
   ===================================================================== */
SELECT 'application_status' AS field,
       application_status_clean AS status_value,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_registrations
FROM staging.registrations_clean
GROUP BY application_status_clean
UNION ALL
SELECT 'completion_status',
       completion_status_clean,
       COUNT(*),
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)
FROM staging.registrations_clean
GROUP BY completion_status_clean
ORDER BY field, registrations DESC;


/* =====================================================================
   W2-Q24 (PART C): DO THE TWO STATUS FIELDS AGREE WITH EACH OTHER?
   Question: Where could the two fields contradict each other?
   Method  : Five checks. Each one counts rows. A count above zero is a
             finding to report, not a row to delete.
   Rule    : The checks use the pattern seen in Part A. Only Accepted and
             Enrolled applications carry a completion outcome.
   ===================================================================== */
SELECT 1 AS n,
       'Accepted or Enrolled, but completion status is Not applicable' AS check_made,
       COUNT(*) AS registrations
FROM staging.registrations_clean
WHERE application_status_clean IN ('Accepted', 'Enrolled')
  AND completion_status_clean = 'Not applicable'
UNION ALL
SELECT 2,
       'Rejected, Withdrawn, Pending or Applied, but with a completion outcome',
       COUNT(*)
FROM staging.registrations_clean
WHERE application_status_clean IN ('Rejected', 'Withdrawn', 'Pending', 'Applied')
  AND completion_status_clean <> 'Not applicable'
UNION ALL
SELECT 3,
       'Application status Completed (stored as an application status)',
       COUNT(*)
FROM staging.registrations_clean
WHERE application_status_clean = 'Completed'
UNION ALL
SELECT 4,
       'Application status Completed, and completion status is Not applicable',
       COUNT(*)
FROM staging.registrations_clean
WHERE application_status_clean = 'Completed'
  AND completion_status_clean = 'Not applicable'
UNION ALL
SELECT 5,
       'Completion status Completed, but application status is not Accepted or Enrolled',
       COUNT(*)
FROM staging.registrations_clean
WHERE completion_status_clean = 'Completed'
  AND application_status_clean NOT IN ('Accepted', 'Enrolled')
ORDER BY n;


/* =====================================================================
   W2-Q24 (PART D): FIELD DEFINITIONS AND HOW EACH FIELD IS TREATED
   Purpose : Record what each field means, taken from the Week 1 data
             dictionary (section 2.5.3), next to what the data shows
             and what the cleaning does.
   Note    : Column 2 is the dataset documentation wording. Column 3 is
             what we observed. Column 4 is the treatment. No meaning is
             added that the documentation does not give.
   ===================================================================== */
SELECT *
FROM (VALUES
 ('signup_date',
  'Date the learner registered',
  'Mixed formats (ISO, day-first slash dates, text dates). All 36,998 converted.',
  'Converted to a date column. Day-first reading chosen from evidence in W2-Q14.'),
 ('application_date',
  'Date the learner submitted an application',
  'Two formats (ISO and day-first slash dates). All 36,998 converted.',
  'Converted to a date column. No value guessed.'),
 ('lead_time_days',
  'Number of days between signup and application',
  'Equals application date minus signup date in all 36,998 rows. Value -2 in 3,119 rows (8.4 percent).',
  'Kept as stored. The -2 rows are flagged, not corrected, because the documentation does not say whether a negative value is valid.'),
 ('application_status',
  'Application status',
  'Spelling and capitalisation differed. Values: Accepted, Applied, Completed, Enrolled, Pending, Rejected, Withdrawn.',
  'Case unified (W2-Q19). Meaning of each value is not defined in the documentation. Completed kept as its own value.'),
 ('match_confidence_pct',
  'Percentage indicating matching confidence',
  'Plain numbers in 33,227 rows, a percent sign in 1,867 rows, missing in 1,904 rows. Range 45 to 99.',
  'Percent sign removed into a numeric column (W2-Q23). Missing values left empty.'),
 ('completion_status',
  'Program completion status',
  'Values Completed, Dropped Out, In Progress and N/A (20,347 rows).',
  'Case unified. N/A kept as Not applicable, not treated as missing, until Excelerate confirms the meaning.')
) AS t(field_name, dictionary_description, what_the_data_shows, treatment);
