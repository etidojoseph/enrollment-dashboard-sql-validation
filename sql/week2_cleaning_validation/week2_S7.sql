/* =====================================================================
   WEEK 2, STAGE S7: THE ANALYTICAL MODEL (CLEAN SCHEMA)
   File    : week2_S7.sql
   Raw data: Not changed. The raw tables in schema public are only read.
   Builds  : clean.learners, clean.programs, clean.registrations (tables)
             clean.registration_analysis (view joining all three)
             clean.data_dictionary (one row per column)
   Reads   : staging.learners_clean, staging.programs_clean,
             staging.registrations_clean (built in W2-Q19 to W2-Q23)
   Run     : In order. Every part can be run again safely.
   ===================================================================== */


/* =====================================================================
   W2-Q25 (PART A): BUILD clean.learners
   Purpose : One row per learner with cleaned values, in a table that
             Week 3 can read without touching the working views.
   Rules   : The clean value and the group value sit side by side.
             age_raw keeps the stored age, so the -4 values stay visible.
             student_full_name is left out because analysis does not need
             a personal name. It stays in the raw table.
             has_registration and registration_count separate "no
             registration observed" from missing data. No learner row is
             removed.
   Run     : Once. It drops and rebuilds the model tables.
   ===================================================================== */
DROP TABLE IF EXISTS clean.registrations CASCADE;
DROP TABLE IF EXISTS clean.learners CASCADE;
DROP TABLE IF EXISTS clean.programs CASCADE;

CREATE TABLE clean.learners AS
SELECT l.learner_key,
       l.learner_pk,
       l.age             AS age_raw,
       l.age_clean       AS age,
       l.age_flag,
       l.gender_clean    AS gender,
       l.gender_group,
       l.home_country_clean        AS home_country,
       l.home_country_group,
       l.base_institution,
       l.ex_college_faculty_clean  AS ex_college_faculty,
       l.academic_major_clean      AS academic_major,
       l.academic_major_group,
       l.degree_level_clean        AS degree_level,
       COALESCE(r.registration_count, 0)        AS registration_count,
       COALESCE(r.registration_count, 0) > 0    AS has_registration
FROM staging.learners_clean l
LEFT JOIN (SELECT learner_key, COUNT(*) AS registration_count
           FROM staging.registrations_clean
           GROUP BY learner_key) r
       ON r.learner_key = l.learner_key;

ALTER TABLE clean.learners ADD PRIMARY KEY (learner_key);


/* =====================================================================
   W2-Q25 (PART B): BUILD clean.programs
   Purpose : One row per program with cleaned funding values and the
             same registration flags.
   Rule    : funding_category is the case-only clean value. funding_group
             holds the assumption (PARTIAL read as Partial Scholarship).
   ===================================================================== */
CREATE TABLE clean.programs AS
SELECT p.program_key,
       p.program_pk,
       p.program_name,
       p.program_category,
       p.managing_organization,
       p.host_country,
       p.duration_weeks,
       p.funding_category_clean AS funding_category,
       p.funding_group,
       COALESCE(r.registration_count, 0)        AS registration_count,
       COALESCE(r.registration_count, 0) > 0    AS has_registration
FROM staging.programs_clean p
LEFT JOIN (SELECT program_key, COUNT(*) AS registration_count
           FROM staging.registrations_clean
           GROUP BY program_key) r
       ON r.program_key = p.program_key;

ALTER TABLE clean.programs ADD PRIMARY KEY (program_key);


/* =====================================================================
   W2-Q25 (PART C): BUILD clean.registrations
   Purpose : One row per registration. This is the centre of the model.
   Rules   : Dates are real dates, with the original format recorded.
             lead_time_days is kept as stored, with a flag for the -2
             rows. Statuses are case unified. match_confidence_pct is
             numeric. The original text values stay in the raw table and
             can be reached through enrollment_pk.
   Keys    : The foreign keys are added last. They only succeed if every
             registration matches a learner and a program, which W2-Q8 to
             W2-Q13 showed. Nothing is deleted to make them pass.
   ===================================================================== */
CREATE TABLE clean.registrations AS
SELECT enrollment_pk,
       learner_key,
       program_key,
       signup_date_clean       AS signup_date,
       signup_date_format,
       application_date_clean  AS application_date,
       application_date_format,
       lead_time_days,
       lead_time_flag,
       application_status_clean AS application_status,
       completion_status_clean  AS completion_status,
       completed_without_outcome_flag,
       match_confidence_clean   AS match_confidence_pct,
       match_confidence_format
FROM staging.registrations_clean;

ALTER TABLE clean.registrations ADD PRIMARY KEY (enrollment_pk);
ALTER TABLE clean.registrations
      ADD CONSTRAINT fk_registrations_learner
      FOREIGN KEY (learner_key) REFERENCES clean.learners (learner_key);
ALTER TABLE clean.registrations
      ADD CONSTRAINT fk_registrations_program
      FOREIGN KEY (program_key) REFERENCES clean.programs (program_key);
CREATE INDEX idx_registrations_learner ON clean.registrations (learner_key);
CREATE INDEX idx_registrations_program ON clean.registrations (program_key);


/* =====================================================================
   W2-Q26: BUILD THE JOINED VIEW clean.registration_analysis
   Purpose : One flat table for the Week 3 dashboard and for SQL
             analysis, built from the three clean tables.
   Join    : LEFT JOIN from registrations to learners and to programs on
             the verified keys. Every registration is kept once.
   Why a view: The data is not copied again, so the flat table can never
             disagree with the three tables.
   Note    : Learners and programs with no registration do not appear in
             this view. They stay in clean.learners and clean.programs.
   ===================================================================== */
CREATE OR REPLACE VIEW clean.registration_analysis AS
SELECT r.enrollment_pk,
       r.learner_key,
       r.program_key,
       r.signup_date,
       r.application_date,
       r.lead_time_days,
       r.lead_time_flag,
       r.application_status,
       r.completion_status,
       r.completed_without_outcome_flag,
       r.match_confidence_pct,
       l.age,
       l.age_flag,
       l.gender,
       l.gender_group,
       l.home_country,
       l.home_country_group,
       l.base_institution,
       l.ex_college_faculty,
       l.academic_major,
       l.academic_major_group,
       l.degree_level,
       p.program_name,
       p.program_category,
       p.managing_organization,
       p.host_country,
       p.duration_weeks,
       p.funding_category,
       p.funding_group
FROM clean.registrations r
LEFT JOIN clean.learners l ON l.learner_key = r.learner_key
LEFT JOIN clean.programs p ON p.program_key = r.program_key;


/* =====================================================================
   W2-Q27: CHECK THE MODEL
   Question: Does the model keep every record, keep keys unique, keep
             every relationship, and avoid duplicating registrations?
   Method  : Ten checks in one result. Each row says what is compared.
   ===================================================================== */
SELECT 1 AS n, 'Raw registration_enrollments rows' AS measure, COUNT(*) AS value
FROM registration_enrollments
UNION ALL
SELECT 2, 'clean.registrations rows', COUNT(*) FROM clean.registrations
UNION ALL
SELECT 3, 'Raw learners_demographics rows', COUNT(*) FROM learners_demographics
UNION ALL
SELECT 4, 'clean.learners rows', COUNT(*) FROM clean.learners
UNION ALL
SELECT 5, 'Raw organization_programs rows', COUNT(*) FROM organization_programs
UNION ALL
SELECT 6, 'clean.programs rows', COUNT(*) FROM clean.programs
UNION ALL
SELECT 7, 'Registrations with no matching learner or program',
       COUNT(*) FROM clean.registrations r
       WHERE NOT EXISTS (SELECT 1 FROM clean.learners l WHERE l.learner_key = r.learner_key)
          OR NOT EXISTS (SELECT 1 FROM clean.programs p WHERE p.program_key = r.program_key)
UNION ALL
SELECT 8, 'clean.registration_analysis rows', COUNT(*) FROM clean.registration_analysis
UNION ALL
SELECT 9, 'clean.registration_analysis distinct enrollments',
       COUNT(DISTINCT enrollment_pk) FROM clean.registration_analysis
UNION ALL
SELECT 10, 'Registration count held in learners and in programs differ by',
       ABS((SELECT SUM(registration_count) FROM clean.learners)
         - (SELECT SUM(registration_count) FROM clean.programs))
ORDER BY n;


/* =====================================================================
   W2-Q27 (PART B): LEARNERS AND PROGRAMS WITH NO OBSERVED REGISTRATION
   Question: How many learners and programs have no registration in the
             supplied registration file?
   Why     : These are programs and learners with no observed enrollment.
             They are not missing data, because their own fields are
             complete. They stay in the model with has_registration false.
   ===================================================================== */
SELECT 'learners' AS entity,
       COUNT(*) AS total_rows,
       COUNT(*) FILTER (WHERE has_registration)     AS with_registration,
       COUNT(*) FILTER (WHERE NOT has_registration) AS no_observed_registration,
       ROUND(100.0 * COUNT(*) FILTER (WHERE NOT has_registration) / COUNT(*), 1) AS pct_without
FROM clean.learners
UNION ALL
SELECT 'programs',
       COUNT(*),
       COUNT(*) FILTER (WHERE has_registration),
       COUNT(*) FILTER (WHERE NOT has_registration),
       ROUND(100.0 * COUNT(*) FILTER (WHERE NOT has_registration) / COUNT(*), 1)
FROM clean.programs;


/* =====================================================================
   W2-Q28 (PART A): BUILD THE DATA DICTIONARY
   Purpose : Record every column of the three clean tables, with its
             meaning and its source, so any reader can use the model.
   Run     : Once. It drops and rebuilds clean.data_dictionary.
   ===================================================================== */
DROP TABLE IF EXISTS clean.data_dictionary;
CREATE TABLE clean.data_dictionary AS
SELECT *
FROM (VALUES
 ('learners','learner_key','Learner identifier after trimming, upper casing and removing prefixes and suffixes. Primary key. Join key to registrations.','Derived from learner_pk (W2-Q8 to W2-Q13)'),
 ('learners','learner_pk','Learner identifier exactly as stored in the raw table.','Raw'),
 ('learners','age_raw','Age exactly as stored.','Raw'),
 ('learners','age','Age with negative values set to empty. Missing ages stay empty.','Cleaned (W2-Q22)'),
 ('learners','age_flag','Valid, Missing in raw data, or Negative value set to missing.','Derived (W2-Q22)'),
 ('learners','gender','Gender with letter case unified. F and M stay as stored. Missing gender is labelled Unknown.','Cleaned (W2-Q21)'),
 ('learners','gender_group','Gender grouped for analysis. F read as Female and M as Male (team assumption).','Assumption (W2-Q21)'),
 ('learners','home_country','Home country with letter case and spaces unified. Country codes (for example EGY) stay as stored.','Cleaned (W2-Q21)'),
 ('learners','home_country_group','Home country grouped for analysis. Codes read as country names (CAN, DEU, EGY, GHA, IND, KEN, NGA, RWA, UK, USA, ZAF), 11 countries in total (team assumption).','Assumption (W2-Q21)'),
 ('learners','base_institution','Base institution as stored. It holds a single value in every row, so no cleaning was needed.','Raw'),
 ('learners','ex_college_faculty','Former college or faculty with spaces trimmed.','Cleaned (W2-Q21)'),
 ('learners','academic_major','Academic major with letter case unified.','Cleaned (W2-Q21)'),
 ('learners','academic_major_group','Academic major grouped for analysis. CS, Comp Sci and Computer Science read as Computer Science; IT and Information Technology read as Information Technology; Business Admin and Business Administration read as Business Administration (team assumption).','Assumption (W2-Q21)'),
 ('learners','degree_level','Degree level with letter case unified. B.Sc., M.Sc., Masters and Undergraduate are kept as separate values.','Cleaned (W2-Q21)'),
 ('learners','registration_count','Number of registrations for this learner in the registration file.','Derived (W2-Q25)'),
 ('learners','has_registration','True when the learner has at least one registration. False means no observed registration, not missing data.','Derived (W2-Q25)'),
 ('programs','program_key','Program identifier after trimming, upper casing and removing prefixes and suffixes. Primary key. Join key to registrations.','Derived from program_pk (W2-Q8 to W2-Q13)'),
 ('programs','program_pk','Program identifier exactly as stored in the raw table.','Raw'),
 ('programs','program_name','Program name as stored. No spelling variants were found.','Raw'),
 ('programs','program_category','Program category as stored.','Raw'),
 ('programs','managing_organization','Managing organization as stored.','Raw'),
 ('programs','host_country','Host country as stored.','Raw'),
 ('programs','duration_weeks','Program length in weeks as stored.','Raw'),
 ('programs','funding_category','Funding category with letter case unified. PARTIAL stays as stored.','Cleaned (W2-Q21)'),
 ('programs','funding_group','Funding grouped for analysis. PARTIAL read as Partial Scholarship (team assumption).','Assumption (W2-Q21)'),
 ('programs','registration_count','Number of registrations for this program in the registration file.','Derived (W2-Q25)'),
 ('programs','has_registration','True when the program has at least one registration. False means no observed enrollment, not missing data.','Derived (W2-Q25)'),
 ('registrations','enrollment_pk','Enrollment identifier as stored. Primary key.','Raw'),
 ('registrations','learner_key','Learner join key. Foreign key to learners.','Derived (W2-Q8 to W2-Q13)'),
 ('registrations','program_key','Program join key. Foreign key to programs.','Derived (W2-Q8 to W2-Q13)'),
 ('registrations','signup_date','Date the learner registered, as a real date. Slash dates read day first.','Cleaned (W2-Q14, W2-Q15)'),
 ('registrations','signup_date_format','Format the stored signup date had before conversion.','Derived (W2-Q15)'),
 ('registrations','application_date','Date the learner submitted an application, as a real date. Slash dates read day first.','Cleaned (W2-Q14, W2-Q15)'),
 ('registrations','application_date_format','Format the stored application date had before conversion.','Derived (W2-Q15)'),
 ('registrations','lead_time_days','Number of days between signup and application, as stored. Equals application date minus signup date in every row. The value -2 is kept.','Raw, verified (W2-Q16)'),
 ('registrations','lead_time_flag','Application before signup, Same day, or Application after signup.','Derived (W2-Q17)'),
 ('registrations','application_status','Application status with letter case unified. Meaning of each value is not defined in the dataset documentation.','Cleaned (W2-Q19)'),
 ('registrations','completion_status','Program completion status with letter case unified. N/A is kept as Not applicable.','Cleaned (W2-Q19)'),
 ('registrations','completed_without_outcome_flag','True when the application status is Completed but the completion status is Not applicable.','Derived (W2-Q19)'),
 ('registrations','match_confidence_pct','Match confidence as a number from 45 to 99. Percent signs removed. Missing values left empty.','Cleaned (W2-Q23)'),
 ('registrations','match_confidence_format','Plain number, Number with % sign, or Missing in raw data.','Derived (W2-Q23)')
) AS d(table_name, column_name, meaning, source_or_rule);


/* =====================================================================
   W2-Q28 (PART B): DOES THE DICTIONARY COVER EVERY COLUMN?
   Question: Is any column of the three clean tables undocumented, or any
             documented column missing from the tables?
   Method  : Compare the dictionary with the database column list.
   ===================================================================== */
SELECT 'Columns in clean tables' AS measure, COUNT(*) AS value
FROM information_schema.columns
WHERE table_schema = 'clean'
  AND table_name IN ('learners', 'programs', 'registrations')
UNION ALL
SELECT 'Rows in the data dictionary', COUNT(*) FROM clean.data_dictionary
UNION ALL
SELECT 'Columns with no dictionary row', COUNT(*)
FROM information_schema.columns c
WHERE c.table_schema = 'clean'
  AND c.table_name IN ('learners', 'programs', 'registrations')
  AND NOT EXISTS (SELECT 1 FROM clean.data_dictionary d
                  WHERE d.table_name = c.table_name
                    AND d.column_name = c.column_name)
UNION ALL
SELECT 'Dictionary rows with no column', COUNT(*)
FROM clean.data_dictionary d
WHERE NOT EXISTS (SELECT 1 FROM information_schema.columns c
                  WHERE c.table_schema = 'clean'
                    AND c.table_name = d.table_name
                    AND c.column_name = d.column_name);


/* =====================================================================
   W2-Q28 (PART C): THE DATA DICTIONARY
   ===================================================================== */
SELECT d.table_name, d.column_name, c.data_type, d.meaning, d.source_or_rule
FROM clean.data_dictionary d
JOIN information_schema.columns c
  ON c.table_schema = 'clean'
 AND c.table_name = d.table_name
 AND c.column_name = d.column_name
ORDER BY d.table_name, c.ordinal_position;
