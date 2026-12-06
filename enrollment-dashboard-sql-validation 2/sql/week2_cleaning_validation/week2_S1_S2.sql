/* =====================================================================
   TEAM 2 | WEEK 2 | DATA CLEANING & VALIDATION REPORT
   Script 1 of the Week 2 work: S1 (Environment and safeguards) and
   S2 (Table structures and relationships)

   Database : team_2_excelerate_eda
   Tables   : registration_enrollments, learners_demographics,
              organization_programs  (names as in Week 1, section 2.1)

   HOW TO USE THIS FILE
   - Run ONE query at a time, in the order shown, and screenshot the
     query together with its output.
   - Queries are labelled W2-Q1, W2-Q2 and so on. (Week 1 used Queries 1-36.)
   - Every query in this script is READ-ONLY unless its header says
     "CHANGES DATA: only creates ... in the staging schema".
   - No query in this script edits, updates or deletes the raw tables.
   ===================================================================== */


/* #####################################################################
   S1. ENVIRONMENT AND SAFEGUARDS
   ##################################################################### */


/* ---------------------------------------------------------------------
   W2-Q1 | Confirm the database session
   PURPOSE      : Prove that Week 2 work runs in the project database and
                  record the PostgreSQL version and user account used.
   HOW IT WORKS : current_database(), current_user and the server_version
                  setting are built-in PostgreSQL functions. They read the
                  session details. No table is used.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
SELECT
  current_database()                AS database_name,
  current_user                      AS user_name,
  current_setting('server_version') AS server_version;


/* ---------------------------------------------------------------------
   W2-Q2 | Table and column inventory (names and data types)
   PURPOSE      : List every column of the three working tables with its
                  data type, so scripts match the real structure and the
                  names can be compared with the Week 1 report (2.1).
   HOW IT WORKS : information_schema.columns is PostgreSQL's catalogue of
                  all columns. The query keeps the public schema only.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
SELECT
  table_name,
  ordinal_position AS position,
  column_name,
  data_type
FROM information_schema.columns
WHERE table_schema = 'public'
ORDER BY table_name, ordinal_position;


/* ---------------------------------------------------------------------
   W2-Q3 | Row counts and fingerprint of the three raw tables
   PURPOSE      : Record how many rows each raw table holds and a
                  fingerprint of every row. If any raw value ever changed,
                  the fingerprint would change. The query is run again in
                  the validation stage (S11) to prove the raw data is
                  unchanged.
   HOW IT WORKS : COUNT(*) counts the rows. t::text turns each row into one
                  text string, string_agg joins all strings in a fixed
                  order, and md5() reduces the result to a short code.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
SELECT 'registration_enrollments' AS table_name,
       COUNT(*)                   AS row_count,
       md5(string_agg(t::text, '|' ORDER BY t::text)) AS fingerprint
FROM registration_enrollments t
UNION ALL
SELECT 'learners_demographics',
       COUNT(*),
       md5(string_agg(t::text, '|' ORDER BY t::text))
FROM learners_demographics t
UNION ALL
SELECT 'organization_programs',
       COUNT(*),
       md5(string_agg(t::text, '|' ORDER BY t::text))
FROM organization_programs t;


/* ---------------------------------------------------------------------
   W2-Q4 | Check the three integer columns against the Week 1 results
   PURPOSE      : age, duration_weeks and lead_time_days are stored as
                  integer in this database. In the Week 1 report every
                  column was stored as text. This query confirms that the
                  three integer columns hold the same values that Week 1
                  recorded, so nothing was lost or changed by the type.
   HOW IT WORKS : Each row of the result is one check. "result" is
                  calculated from the table now. "week_1_value" is the
                  figure printed in the Week 1 report (query number shown
                  in the source column). "comparison" says Match or
                  DIFFERENT.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
WITH checks AS (
  /* ---- age (Week 1 Queries 23 and 24) ---- */
  SELECT 1 AS sort_order, 'age' AS column_checked, 'Rows in the table' AS check_description,
         COUNT(*)::bigint AS result, 31412::bigint AS week_1_value, 'Query 24' AS week_1_source
  FROM learners_demographics
  UNION ALL
  SELECT 2, 'age', 'Rows with no value (NULL)',
         COUNT(*) FILTER (WHERE age IS NULL), 668, 'Query 23'
  FROM learners_demographics
  UNION ALL
  SELECT 3, 'age', 'Rows with the value -4',
         COUNT(*) FILTER (WHERE age = -4), 326, 'Query 24'
  FROM learners_demographics
  UNION ALL
  SELECT 4, 'age', 'Lowest age, ignoring -4',
         MIN(age) FILTER (WHERE age > 0), 17, 'Query 24'
  FROM learners_demographics
  UNION ALL
  SELECT 5, 'age', 'Highest age',
         MAX(age), 35, 'Query 24'
  FROM learners_demographics
  /* ---- duration_weeks (Week 1 Query 33) ---- */
  UNION ALL
  SELECT 6, 'duration_weeks', 'Rows in the table',
         COUNT(*), 32319, 'Query 1'
  FROM organization_programs
  UNION ALL
  SELECT 7, 'duration_weeks', 'Rows with no value (NULL)',
         COUNT(*) FILTER (WHERE duration_weeks IS NULL), 0, 'Query 32'
  FROM organization_programs
  UNION ALL
  SELECT 8, 'duration_weeks', 'Distinct values',
         COUNT(DISTINCT duration_weeks), 5, 'Query 33'
  FROM organization_programs
  UNION ALL
  SELECT 9, 'duration_weeks', 'Rows with 6 weeks',
         COUNT(*) FILTER (WHERE duration_weeks = 6), 8144, 'Query 33'
  FROM organization_programs
  UNION ALL
  SELECT 10, 'duration_weeks', 'Rows with 8 weeks',
         COUNT(*) FILTER (WHERE duration_weeks = 8), 8039, 'Query 33'
  FROM organization_programs
  UNION ALL
  SELECT 11, 'duration_weeks', 'Rows with 10 weeks',
         COUNT(*) FILTER (WHERE duration_weeks = 10), 4038, 'Query 33'
  FROM organization_programs
  UNION ALL
  SELECT 12, 'duration_weeks', 'Rows with 12 weeks',
         COUNT(*) FILTER (WHERE duration_weeks = 12), 8038, 'Query 33'
  FROM organization_programs
  UNION ALL
  SELECT 13, 'duration_weeks', 'Rows with 16 weeks',
         COUNT(*) FILTER (WHERE duration_weeks = 16), 4060, 'Query 33'
  FROM organization_programs
  /* ---- lead_time_days (Week 1 Query 5) ---- */
  UNION ALL
  SELECT 14, 'lead_time_days', 'Rows in the table',
         COUNT(*), 36998, 'Query 1'
  FROM registration_enrollments
  UNION ALL
  SELECT 15, 'lead_time_days', 'Rows with no value (NULL)',
         COUNT(*) FILTER (WHERE lead_time_days IS NULL), 0, 'Query 10'
  FROM registration_enrollments
  UNION ALL
  SELECT 16, 'lead_time_days', 'Distinct values',
         COUNT(DISTINCT lead_time_days), 12, 'Query 5'
  FROM registration_enrollments
  UNION ALL
  SELECT 17, 'lead_time_days', 'Lowest value',
         MIN(lead_time_days), -2, 'Query 5'
  FROM registration_enrollments
  UNION ALL
  SELECT 18, 'lead_time_days', 'Highest value',
         MAX(lead_time_days), 90, 'Query 5'
  FROM registration_enrollments
  UNION ALL
  SELECT 19, 'lead_time_days', 'Rows with the value -2',
         COUNT(*) FILTER (WHERE lead_time_days = -2), 3119, 'Query 5'
  FROM registration_enrollments
  UNION ALL
  SELECT 20, 'lead_time_days', 'Rows with the value 90',
         COUNT(*) FILTER (WHERE lead_time_days = 90), 3051, 'Query 5'
  FROM registration_enrollments
)
SELECT column_checked,
       check_description,
       result,
       week_1_value,
       week_1_source,
       CASE WHEN result = week_1_value THEN 'Match' ELSE 'DIFFERENT' END AS comparison
FROM checks
ORDER BY sort_order;


/* ---------------------------------------------------------------------
   CREATE SCHEMAS | Separate working areas (no raw data is touched)
   CHANGES DATA : only creates two empty schemas.
   PURPOSE      : The raw tables stay in the public schema and are never
                  edited. Test work goes in "staging". The cleaned tables
                  and the integrated dataset go in "clean". This keeps raw
                  and cleaned data clearly separate, as the deliverable
                  requires.
   --------------------------------------------------------------------- */
CREATE SCHEMA IF NOT EXISTS staging;   -- tests, normalised keys, parsing checks
CREATE SCHEMA IF NOT EXISTS clean;     -- cleaned tables and integrated dataset


/* ---------------------------------------------------------------------
   W2-Q5 | Schemas now present
   PURPOSE      : Show that the working areas exist next to the raw data.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
SELECT schema_name
FROM information_schema.schemata
WHERE schema_name IN ('public', 'staging', 'clean')
ORDER BY schema_name;


/* ---------------------------------------------------------------------
   SAVE BASELINE | Store the W2-Q3 result so it can be compared later
   CHANGES DATA : only creates one small table in the staging schema.
   PURPOSE      : Keeps the row counts and fingerprints from the start of
                  Week 2. The validation stage compares new values with
                  this table to prove the raw data is unchanged.
   --------------------------------------------------------------------- */
CREATE TABLE IF NOT EXISTS staging.raw_baseline AS
SELECT 'registration_enrollments' AS table_name,
       COUNT(*) AS row_count,
       md5(string_agg(t::text, '|' ORDER BY t::text)) AS fingerprint,
       now() AS captured_at
FROM registration_enrollments t
UNION ALL
SELECT 'learners_demographics', COUNT(*),
       md5(string_agg(t::text, '|' ORDER BY t::text)), now()
FROM learners_demographics t
UNION ALL
SELECT 'organization_programs', COUNT(*),
       md5(string_agg(t::text, '|' ORDER BY t::text)), now()
FROM organization_programs t;


/* #####################################################################
   S2. TABLE STRUCTURES AND RELATIONSHIPS
   ##################################################################### */


/* ---------------------------------------------------------------------
   W2-Q6 | Key columns side by side (primary keys and foreign keys)
   PURPOSE      : Identify which columns can identify a row (primary keys)
                  and which columns point to another table (foreign keys).
   HOW IT WORKS : A primary key has as many distinct values as rows and no
                  NULLs. A foreign key repeats, because one learner or one
                  program can appear in many registrations.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
SELECT 'registration_enrollments.enrollment_pk' AS key_column,
       COUNT(*)                                  AS total_rows,
       COUNT(DISTINCT enrollment_pk)             AS distinct_as_stored,
       COUNT(*) FILTER (WHERE enrollment_pk IS NULL) AS null_values
FROM registration_enrollments
UNION ALL
SELECT 'registration_enrollments.learner_fk', COUNT(*),
       COUNT(DISTINCT learner_fk),
       COUNT(*) FILTER (WHERE learner_fk IS NULL)
FROM registration_enrollments
UNION ALL
SELECT 'registration_enrollments.program_fk', COUNT(*),
       COUNT(DISTINCT program_fk),
       COUNT(*) FILTER (WHERE program_fk IS NULL)
FROM registration_enrollments
UNION ALL
SELECT 'learners_demographics.learner_pk', COUNT(*),
       COUNT(DISTINCT learner_pk),
       COUNT(*) FILTER (WHERE learner_pk IS NULL)
FROM learners_demographics
UNION ALL
SELECT 'organization_programs.program_pk', COUNT(*),
       COUNT(DISTINCT program_pk),
       COUNT(*) FILTER (WHERE program_pk IS NULL)
FROM organization_programs;


/* ---------------------------------------------------------------------
   W2-Q7 | What one row of organization_programs represents
   PURPOSE      : Program name is the program-level identifier, so each
                  row must not be counted as a separate program. This query shows how many rows share
                  one program name and how much each name varies.
   HOW IT WORKS : The inner query (per_name) counts rows and distinct
                  values for each program_name. The outer query then takes
                  the smallest, average and largest figures across names.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
WITH per_name AS (
  SELECT program_name,
         COUNT(*)                              AS program_rows,
         COUNT(DISTINCT program_category)      AS categories,
         COUNT(DISTINCT managing_organization) AS organizations,
         COUNT(DISTINCT host_country)          AS host_countries,
         COUNT(DISTINCT duration_weeks)        AS durations,
         COUNT(DISTINCT funding_category)      AS funding_spellings
  FROM organization_programs
  GROUP BY program_name
)
SELECT COUNT(*)                    AS distinct_program_names,
       MIN(program_rows)           AS fewest_rows_per_name,
       ROUND(AVG(program_rows), 1) AS average_rows_per_name,
       MAX(program_rows)           AS most_rows_per_name,
       MAX(categories)             AS max_categories_per_name,
       MAX(organizations)          AS max_organizations_per_name,
       MAX(host_countries)         AS max_host_countries_per_name,
       MAX(durations)              AS max_durations_per_name,
       MAX(funding_spellings)      AS max_funding_spellings_per_name
FROM per_name;
