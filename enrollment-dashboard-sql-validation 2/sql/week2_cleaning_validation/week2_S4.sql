/* =====================================================================
   WEEK 2, STAGE S4: DATES
   File    : week2_S4.sql
   Raw data: Not changed. Every query below only reads.
   ===================================================================== */


/* =====================================================================
   W2-Q14: ARE SLASH DATES (NN/NN/YYYY) DAY-FIRST OR MONTH-FIRST?
   Why     : A date such as 03/04/2024 could be 3 April or 4 March.
             An ambiguous date is never guessed, so it is tested.
   Method  : Take the rows where BOTH signup_date and application_date use
             the slash format. Read the dates two ways (day-first and
             month-first) and subtract signup from application. The
             correct reading should reproduce the stored lead_time_days.
   Output  : 6 rows of counts.
   ===================================================================== */
WITH slash AS (
  SELECT enrollment_pk, lead_time_days,
         split_part(signup_date,'/',1)::int      AS s_a,
         split_part(signup_date,'/',2)::int      AS s_b,
         split_part(signup_date,'/',3)::int      AS s_y,
         split_part(application_date,'/',1)::int AS a_a,
         split_part(application_date,'/',2)::int AS a_b,
         split_part(application_date,'/',3)::int AS a_y
  FROM registration_enrollments
  WHERE signup_date      ~ '^\d{1,2}/\d{1,2}/\d{4}$'
    AND application_date ~ '^\d{1,2}/\d{1,2}/\d{4}$'
),
tested AS (
  SELECT *,
         -- Reading 1: first number is the day, second is the month
         (make_date(a_y, a_b, a_a) - make_date(s_y, s_b, s_a)) AS dayfirst_diff,
         -- Reading 2: first number is the month. Only possible when every
         -- part is 12 or below, so other rows are left empty (NULL).
         CASE WHEN s_a<=12 AND s_b<=12 AND a_a<=12 AND a_b<=12
              THEN (make_date(a_y, a_a, a_b) - make_date(s_y, s_a, s_b)) END AS monthfirst_diff
  FROM slash
  WHERE s_b <= 12 AND a_b <= 12      -- keeps rows where day-first is a valid date
)
SELECT 1 AS n, 'Rows where both dates use NN/NN/YYYY' AS measure,
       (SELECT COUNT(*) FROM slash) AS value
UNION ALL
SELECT 2, 'First part above 12 (can only be a day)',
       (SELECT COUNT(*) FROM slash WHERE s_a > 12 OR a_a > 12)
UNION ALL
SELECT 3, 'Second part above 12 (would force month-first)',
       (SELECT COUNT(*) FROM slash WHERE s_b > 12 OR a_b > 12)
UNION ALL
SELECT 4, 'Rows where day-first gives the stored lead_time_days',
       COUNT(*) FILTER (WHERE dayfirst_diff = lead_time_days) FROM tested
UNION ALL
SELECT 5, 'Rows where month-first gives the stored lead_time_days (testable rows only)',
       COUNT(*) FILTER (WHERE monthfirst_diff = lead_time_days) FROM tested
UNION ALL
SELECT 6, 'Testable rows (every part 12 or below)',
       COUNT(*) FILTER (WHERE monthfirst_diff IS NOT NULL) FROM tested
ORDER BY n;


/* =====================================================================
   W2-Q15 (PART A): BUILD REAL DATE COLUMNS
   Purpose : Convert the three text date formats into one DATE type,
             and record which format each value came from.
   Rules   : ISO text (YYYY-MM-DD)  -> read as is
             NN/NN/YYYY             -> day first (evidence: W2-Q14)
             Mon D, YYYY            -> month name, day, year
             Anything else          -> flagged 'Unrecognised', left empty
             (NULL). We never guess a date.
   Raw data: Not changed. The original text columns stay in the view
             beside the new *_clean columns.
   ===================================================================== */
-- Helper 1: names the format of a date text
CREATE OR REPLACE FUNCTION staging.parse_date_flag(raw text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN raw IS NULL OR TRIM(raw) = ''              THEN 'Blank'
    WHEN TRIM(raw) ~ '^\d{4}-\d{2}-\d{2}$'          THEN 'ISO (YYYY-MM-DD)'
    WHEN TRIM(raw) ~ '^\d{1,2}/\d{1,2}/\d{4}$'      THEN 'Slash (day first)'
    WHEN TRIM(raw) ~ '^[A-Za-z]{3} \d{1,2}, \d{4}$' THEN 'Text (Mon D, YYYY)'
    ELSE 'Unrecognised' END;
$$;

-- Helper 2: converts the date text to a DATE using the rule for its format
CREATE OR REPLACE FUNCTION staging.parse_date(raw text) RETURNS date LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE staging.parse_date_flag(raw)
    WHEN 'ISO (YYYY-MM-DD)'   THEN TRIM(raw)::date
    WHEN 'Slash (day first)'  THEN make_date(split_part(TRIM(raw),'/',3)::int,
                                             split_part(TRIM(raw),'/',2)::int,
                                             split_part(TRIM(raw),'/',1)::int)
    WHEN 'Text (Mon D, YYYY)' THEN to_date(TRIM(raw), 'Mon DD, YYYY')
  END;
$$;

-- View: registrations with clean dates and a format flag for each date
CREATE OR REPLACE VIEW staging.registrations_dated AS
SELECT r.*,
       staging.parse_date(r.signup_date)           AS signup_date_clean,
       staging.parse_date_flag(r.signup_date)      AS signup_date_format,
       staging.parse_date(r.application_date)      AS application_date_clean,
       staging.parse_date_flag(r.application_date) AS application_date_format
FROM staging.registration_keyed r;


/* =====================================================================
   W2-Q15 (PART B): CHECK THE DATE CONVERSION
   Question: Was every date converted, and are the date ranges sensible?
   Method  : For each column and format, count rows found, rows converted
             and rows not converted, with the earliest and latest date.
   ===================================================================== */
SELECT 'signup_date' AS column_name, signup_date_format AS format_found,
       COUNT(*) AS rows_found,
       COUNT(signup_date_clean) AS rows_converted,
       COUNT(*) - COUNT(signup_date_clean) AS rows_not_converted,
       MIN(signup_date_clean) AS earliest, MAX(signup_date_clean) AS latest
FROM staging.registrations_dated
GROUP BY signup_date_format
UNION ALL
SELECT 'application_date', application_date_format,
       COUNT(*), COUNT(application_date_clean),
       COUNT(*) - COUNT(application_date_clean),
       MIN(application_date_clean), MAX(application_date_clean)
FROM staging.registrations_dated
GROUP BY application_date_format
ORDER BY column_name, format_found;


/* =====================================================================
   W2-Q16 (PART A): DATE ORDER AND LEAD TIME CHECK
   Question: Is the application date ever before the signup date, and does
             the stored lead_time_days agree with the converted dates?
   Method  : Subtract signup_date_clean from application_date_clean and
             count rows by sign. Compare the result with lead_time_days.
   Note    : Rows with the application BEFORE signup are only counted and
             reported here. They are not corrected or removed, because we
             do not yet know what they mean (open question for Excelerate).
   ===================================================================== */
WITH diffs AS (
  SELECT enrollment_pk, lead_time_days,
         (application_date_clean - signup_date_clean) AS computed_days
  FROM staging.registrations_dated
)
SELECT 1 AS n, 'Registrations checked' AS measure,
       COUNT(*) AS value, NULL::numeric AS pct
FROM diffs
UNION ALL
SELECT 2, 'Rows with both dates converted',
       COUNT(*) FILTER (WHERE computed_days IS NOT NULL), NULL FROM diffs
UNION ALL
SELECT 3, 'Application date AFTER signup date',
       COUNT(*) FILTER (WHERE computed_days > 0),
       ROUND(100.0 * COUNT(*) FILTER (WHERE computed_days > 0) / COUNT(*), 1) FROM diffs
UNION ALL
SELECT 4, 'Application date SAME DAY as signup',
       COUNT(*) FILTER (WHERE computed_days = 0),
       ROUND(100.0 * COUNT(*) FILTER (WHERE computed_days = 0) / COUNT(*), 1) FROM diffs
UNION ALL
SELECT 5, 'Application date BEFORE signup date',
       COUNT(*) FILTER (WHERE computed_days < 0),
       ROUND(100.0 * COUNT(*) FILTER (WHERE computed_days < 0) / COUNT(*), 1) FROM diffs
UNION ALL
SELECT 6, 'Stored lead_time_days equals computed days',
       COUNT(*) FILTER (WHERE computed_days = lead_time_days),
       ROUND(100.0 * COUNT(*) FILTER (WHERE computed_days = lead_time_days) / COUNT(*), 1) FROM diffs
UNION ALL
SELECT 7, 'Stored lead_time_days differs from computed days',
       COUNT(*) FILTER (WHERE computed_days IS DISTINCT FROM lead_time_days), NULL FROM diffs
ORDER BY n;


/* =====================================================================
   W2-Q16 (PART B): DISTRIBUTION OF DAYS BETWEEN SIGNUP AND APPLICATION
   Question: Which day gaps occur, and how often?
   Method  : Group registrations by (application date minus signup date).
             SUM(COUNT(*)) OVER () gives the grand total for the percentage.
   ===================================================================== */
SELECT (application_date_clean - signup_date_clean) AS days_application_minus_signup,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_registrations
FROM staging.registrations_dated
GROUP BY 1
ORDER BY 1;
