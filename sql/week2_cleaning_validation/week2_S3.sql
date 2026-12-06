/* =====================================================================
   TEAM 2 | WEEK 2 | DATA CLEANING & VALIDATION REPORT
   Script 2 of the Week 2 work: S3 (Key validation and joins)
   Database : team_2_excelerate_eda
   Run ONE query at a time, in a new query tab, with nothing highlighted,
   then press F5. Screenshot the query together with its output.
   Queries are read-only unless the header says CHANGES DATA.
   ===================================================================== */


/* ---------------------------------------------------------------------
   W2-Q8 | Inventory of ID spellings in the four key columns
   PURPOSE      : Show how many different spellings (forms) each key column
                  uses, and how many values carry extra spaces. Week 1 found
                  that learner and program IDs appear in several forms, so a
                  plain join on the stored values would miss most matches.
   HOW IT WORKS : The first block (all_ids) stacks the four key columns into
                  one list of (column name, ID value) pairs. The second block
                  sorts every ID into one of four forms by looking at its
                  start and end (after TRIM removes spaces), then counts the
                  IDs in each form. It also counts IDs whose stored value
                  differs from its trimmed value (extra spaces).
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
WITH all_ids AS (
  SELECT 'registration_enrollments.learner_fk' AS key_column, learner_fk AS id_value
  FROM registration_enrollments
  UNION ALL
  SELECT 'registration_enrollments.program_fk', program_fk
  FROM registration_enrollments
  UNION ALL
  SELECT 'learners_demographics.learner_pk', learner_pk
  FROM learners_demographics
  UNION ALL
  SELECT 'organization_programs.program_pk', program_pk
  FROM organization_programs
)
SELECT key_column,
       CASE
         WHEN TRIM(id_value) ~ '^(SYS|ORG)-.*-(RAW|REF)$' THEN 'Form 1: SYS-...-RAW or ORG-...-REF'
         WHEN UPPER(TRIM(id_value)) LIKE '%\_SYS'         THEN 'Form 2: LRN_..._SYS or PROG_..._SYS'
         WHEN TRIM(id_value) ~ '^(lrn|prog)_'             THEN 'Form 3: lowercase lrn_ or prog_'
         WHEN TRIM(id_value) ~ '^(LRN|PROG)_'             THEN 'Form 4: LRN_ or PROG_ (no ending)'
         ELSE 'Other (not recognised)'
       END AS id_form,
       COUNT(*)                                            AS total_rows,
       COUNT(*) FILTER (WHERE id_value <> TRIM(id_value))  AS rows_with_extra_spaces
FROM all_ids
GROUP BY key_column, 2
ORDER BY key_column, 2;


/* ---------------------------------------------------------------------
   CREATE NORMALISED KEYS | One rule for turning the four ID forms into one
   CHANGES DATA : creates one function and three views in the staging
                  schema only. The raw tables are not edited.
   PURPOSE      : Week 1 and W2-Q8 show each ID written in four forms. This
                  step defines ONE rule that turns all four forms into the
                  same standard key, and keeps the original ID columns next
                  to it so every change can be traced.
   THE RULE (staging.normalise_id):
                  1. TRIM         remove spaces at the start and end
                  2. UPPER        make every letter a capital
                  3. remove the start  LRN_ or SYS- or PROG_ or ORG-
                  4. remove the end    _SYS or -RAW or -REF
                  Example: '  lrn_EX-stu-xhpflqk  '  becomes  EX-STU-XHPFLQK
   WHY VIEWS    : A view stores a query, not a copy of the data. The raw
                  tables stay the only source of the values, and the keyed
                  views show the raw columns plus the new key columns.
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION staging.normalise_id(raw_id text)
RETURNS text
LANGUAGE sql IMMUTABLE
AS $$
  SELECT regexp_replace(
           regexp_replace(UPPER(TRIM(raw_id)), '^(LRN_|SYS-|PROG_|ORG-)', ''),
           '(_SYS|-RAW|-REF)$', '');
$$;

CREATE OR REPLACE VIEW staging.registration_keyed AS
SELECT r.*,
       staging.normalise_id(r.learner_fk) AS learner_key,
       staging.normalise_id(r.program_fk) AS program_key
FROM registration_enrollments r;

CREATE OR REPLACE VIEW staging.learners_keyed AS
SELECT l.*,
       staging.normalise_id(l.learner_pk) AS learner_key
FROM learners_demographics l;

CREATE OR REPLACE VIEW staging.programs_keyed AS
SELECT p.*,
       staging.normalise_id(p.program_pk) AS program_key
FROM organization_programs p;


/* ---------------------------------------------------------------------
   W2-Q9 | Before and after: two examples of each ID form
   PURPOSE      : Show, with real rows, that the rule turns every form of
                  learner_fk into the same standard key. The stored value is
                  printed inside square brackets so spaces are visible.
   HOW IT WORKS : The classified block gives each row its form (the same
                  four forms as W2-Q8). ROW_NUMBER() OVER (PARTITION BY
                  id_form ORDER BY enrollment_pk) numbers the rows inside
                  each form without collapsing them, so WHERE example_no <= 2
                  keeps the first two examples of each form.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
WITH classified AS (
  SELECT enrollment_pk,
         learner_fk,
         learner_key,
         CASE
           WHEN TRIM(learner_fk) ~ '^(SYS|ORG)-.*-(RAW|REF)$' THEN 'Form 1: SYS-...-RAW'
           WHEN UPPER(TRIM(learner_fk)) LIKE '%\_SYS'         THEN 'Form 2: LRN_..._SYS'
           WHEN TRIM(learner_fk) ~ '^(lrn|prog)_'             THEN 'Form 3: lowercase lrn_'
           ELSE                                                    'Form 4: LRN_ (no ending)'
         END AS id_form
  FROM staging.registration_keyed
),
numbered AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY id_form ORDER BY enrollment_pk) AS example_no
  FROM classified
)
SELECT id_form,
       '[' || learner_fk || ']' AS stored_value,
       learner_key              AS normalised_key
FROM numbered
WHERE example_no <= 2
ORDER BY id_form, example_no;


/* ---------------------------------------------------------------------
   W2-Q10 | Are the normalised keys still unique, and how many true
            learners and programs do the registrations contain?
   PURPOSE      : Standardising IDs can go wrong in two ways. If two
                  different IDs became the same key, the reference tables
                  would hold duplicate keys and a join would multiply rows.
                  This query checks that this did not happen, and counts
                  the distinct learners and programs that the registrations
                  really refer to.
   HOW IT WORKS : For each key column it counts the rows, the distinct values
                  as stored, and the distinct values after normalisation.
                  The last column counts keys that do not have the usual
                  shape (EX-STU- or EX-PRG- followed by exactly 7 letters or
                  digits). It is reported openly and is not used as a rule.
   READ-ONLY    : Yes.
   HOW TO READ  : For the two reference tables (learner_pk, program_pk), the
                  distinct_normalised value must equal total_rows, which
                  proves that normalising merged no two IDs. For the two
                  registration columns, distinct_normalised is the true
                  number of different learners and programs that appear in
                  the registrations. It is lower than distinct_as_stored
                  because one ID was written in several forms.
   --------------------------------------------------------------------- */
SELECT 'learners_demographics.learner_pk' AS key_checked,
       COUNT(*)                            AS total_rows,
       COUNT(DISTINCT learner_pk)          AS distinct_as_stored,
       COUNT(DISTINCT learner_key)         AS distinct_normalised,
       COUNT(*) FILTER (WHERE learner_key !~ '^EX-STU-[A-Z0-9]{7}$') AS rows_outside_standard_shape
FROM staging.learners_keyed
UNION ALL
SELECT 'organization_programs.program_pk',
       COUNT(*),
       COUNT(DISTINCT program_pk),
       COUNT(DISTINCT program_key),
       COUNT(*) FILTER (WHERE program_key !~ '^EX-PRG-[A-Z0-9]{7}$')
FROM staging.programs_keyed
UNION ALL
SELECT 'registration_enrollments.learner_fk',
       COUNT(*),
       COUNT(DISTINCT learner_fk),
       COUNT(DISTINCT learner_key),
       COUNT(*) FILTER (WHERE learner_key !~ '^EX-STU-[A-Z0-9]{7}$')
FROM staging.registration_keyed
UNION ALL
SELECT 'registration_enrollments.program_fk',
       COUNT(*),
       COUNT(DISTINCT program_fk),
       COUNT(DISTINCT program_key),
       COUNT(*) FILTER (WHERE program_key !~ '^EX-PRG-[A-Z0-9]{7}$')
FROM staging.registration_keyed;


/* ---------------------------------------------------------------------
   W2-Q11 | Match rate: do registrations find their learner and program?
   PURPOSE      : Measure how many of the 36,998 registrations can be linked
                  to a learner record and to a program record, using three
                  matching methods in turn. This is the main evidence for
                  the key-standardisation rule.
   THE THREE METHODS
                  1. As stored (exact)       compare the IDs exactly as typed
                  2. Trim and upper-case only remove spaces and capitals
                                              only, keeping prefixes and
                                              endings
                  3. Fully normalised key    the staging.normalise_id rule
   HOW IT WORKS : The counts block counts, for each relationship, how many
                  registration rows have an ID found in the reference table
                  (IN (SELECT ...) looks the ID up in the list of reference
                  IDs). COUNT(*) FILTER (WHERE ...) counts only the rows
                  that match. The final SELECT turns the three counts into
                  three rows per relationship, with the unmatched count and
                  the percentage matched.
   READ-ONLY    : Yes.
   --------------------------------------------------------------------- */
WITH counts AS (
  SELECT 1 AS sort_order,
         'registration.learner_fk to learners_demographics.learner_pk' AS relationship,
         COUNT(*) AS registration_rows,
         COUNT(*) FILTER (WHERE r.learner_fk IN
               (SELECT learner_pk FROM learners_demographics)) AS m_stored,
         COUNT(*) FILTER (WHERE UPPER(TRIM(r.learner_fk)) IN
               (SELECT UPPER(TRIM(learner_pk)) FROM learners_demographics)) AS m_trim_upper,
         COUNT(*) FILTER (WHERE r.learner_key IN
               (SELECT learner_key FROM staging.learners_keyed)) AS m_normalised
  FROM staging.registration_keyed r
  UNION ALL
  SELECT 2,
         'registration.program_fk to organization_programs.program_pk',
         COUNT(*),
         COUNT(*) FILTER (WHERE r.program_fk IN
               (SELECT program_pk FROM organization_programs)),
         COUNT(*) FILTER (WHERE UPPER(TRIM(r.program_fk)) IN
               (SELECT UPPER(TRIM(program_pk)) FROM organization_programs)),
         COUNT(*) FILTER (WHERE r.program_key IN
               (SELECT program_key FROM staging.programs_keyed))
  FROM staging.registration_keyed r
)
SELECT c.relationship,
       v.method,
       c.registration_rows,
       v.matched,
       c.registration_rows - v.matched                   AS unmatched,
       ROUND(100.0 * v.matched / c.registration_rows, 1) AS pct_matched
FROM counts c
CROSS JOIN LATERAL (VALUES
  (1, '1. As stored (exact)',        c.m_stored),
  (2, '2. Trim and upper-case only', c.m_trim_upper),
  (3, '3. Fully normalised key',     c.m_normalised)
) AS v(method_order, method, matched)
ORDER BY c.sort_order, v.method_order;


/* ---------------------------------------------------------------------
   W2-Q12 | Unmatched records in the other direction: learners and
            programs with no registration
   PURPOSE      : W2-Q11 showed that every registration has a learner and a
                  program. This query looks the other way: how many learner
                  records and program records have no registration? The
                  A program with no observed enrollment activity must be
                  kept apart from a record where enrollment data is
                  missing, and unmatched records are never deleted.
   HOW IT WORKS : For each reference table it counts all records, and the
                  records whose standardised key appears at least once in
                  the registrations (IN (SELECT ...)). The third row repeats
                  the check at program-name level, counting a program name
                  as active if any of its offerings has a registration.
                  The final SELECT adds the count and percentage without
                  registrations.
   READ-ONLY    : Yes.
   HOW TO READ  : "Without registrations" means no registration was
                  observed in the supplied data. The data cannot show
                  whether that is true inactivity or registrations that are
                  missing from the file, so no record is deleted and the
                  point is listed as a limitation.
   --------------------------------------------------------------------- */
WITH coverage AS (
  SELECT 1 AS sort_order,
         'Learners (learners_demographics rows)' AS reference_records,
         COUNT(*) AS total_records,
         COUNT(*) FILTER (WHERE l.learner_key IN
               (SELECT learner_key FROM staging.registration_keyed)) AS with_registrations
  FROM staging.learners_keyed l
  UNION ALL
  SELECT 2,
         'Program offerings (organization_programs rows)',
         COUNT(*),
         COUNT(*) FILTER (WHERE p.program_key IN
               (SELECT program_key FROM staging.registration_keyed))
  FROM staging.programs_keyed p
  UNION ALL
  SELECT 3,
         'Program names (distinct program_name)',
         COUNT(DISTINCT p.program_name),
         COUNT(DISTINCT p.program_name) FILTER (WHERE p.program_key IN
               (SELECT program_key FROM staging.registration_keyed))
  FROM staging.programs_keyed p
)
SELECT reference_records,
       total_records,
       with_registrations,
       total_records - with_registrations                              AS without_registrations,
       ROUND(100.0 * (total_records - with_registrations) / total_records, 1) AS pct_without_registrations
FROM coverage
ORDER BY sort_order;


/* =====================================================================
   BUILD THE INTEGRATED VIEW: staging.integrated_registrations
   Purpose : One row per registration, with the learner and program
             details attached using the standardised keys.
   Join    : LEFT JOIN from registrations, so no registration can be lost.
   Note    : student_full_name is left out on purpose (data minimisation).
             It is not needed for any analysis and can be added back.
   Raw data: Not changed. This is a view over the raw tables.
   ===================================================================== */
CREATE OR REPLACE VIEW staging.integrated_registrations AS
SELECT r.enrollment_pk, r.learner_key, r.program_key,
       r.learner_fk, r.program_fk,
       r.signup_date, r.application_date, r.lead_time_days,
       r.application_status, r.match_confidence_pct, r.completion_status,
       l.learner_pk, l.age, l.gender, l.home_country, l.base_institution,
       l.ex_college_faculty, l.academic_major, l.degree_level,
       p.program_pk, p.program_name, p.program_category,
       p.managing_organization, p.host_country, p.duration_weeks, p.funding_category
FROM staging.registration_keyed r
LEFT JOIN staging.learners_keyed l ON l.learner_key = r.learner_key
LEFT JOIN staging.programs_keyed p ON p.program_key = r.program_key;


/* =====================================================================
   W2-Q13: JOIN DUPLICATION CHECK
   Question: Does joining the three tables add, drop or repeat any
             registration rows?
   Method  : Count rows after each join step and compare with the 36,998
             registrations in the raw table. Step 7 runs the join in the
             opposite direction to show why direction matters.
   ===================================================================== */
WITH steps AS (
  SELECT 1 AS step_no, 'Registrations (base table, no join)' AS step,
         COUNT(*) AS rows_returned, 36998::bigint AS expected_rows
  FROM registration_enrollments
  UNION ALL
  SELECT 2, 'Registrations LEFT JOIN learners (standardised key)', COUNT(*), 36998
  FROM staging.registration_keyed r
  LEFT JOIN staging.learners_keyed l ON l.learner_key = r.learner_key
  UNION ALL
  SELECT 3, 'Registrations LEFT JOIN learners LEFT JOIN programs (integrated view)', COUNT(*), 36998
  FROM staging.integrated_registrations
  UNION ALL
  SELECT 4, 'Distinct enrollment_pk in the integrated view', COUNT(DISTINCT enrollment_pk), 36998
  FROM staging.integrated_registrations
  UNION ALL
  SELECT 5, 'Rows with no learner match', COUNT(*) FILTER (WHERE learner_pk IS NULL), 0
  FROM staging.integrated_registrations
  UNION ALL
  SELECT 6, 'Rows with no program match', COUNT(*) FILTER (WHERE program_pk IS NULL), 0
  FROM staging.integrated_registrations
  UNION ALL
  SELECT 7, 'For comparison: learners LEFT JOIN registrations (opposite direction)', COUNT(*), NULL
  FROM staging.learners_keyed l
  LEFT JOIN staging.registration_keyed r ON r.learner_key = l.learner_key
)
SELECT step_no, step, rows_returned, expected_rows,
       CASE WHEN expected_rows IS NULL THEN 'For comparison'
            WHEN rows_returned = expected_rows THEN 'OK'
            ELSE 'CHECK' END AS result
FROM steps
ORDER BY step_no;
