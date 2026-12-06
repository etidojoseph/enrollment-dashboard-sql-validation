/* =====================================================================
   W3-Q1: IS THE VIEW READY FOR THE DASHBOARD? (Phase 2, step 1)
   PURPOSE : Confirm that clean.integrated_enrollments has no duplicate
             registrations, that every registration has a learner and a
             program, and what date range the data covers.
   HOW     : One row per measure. Each count is taken from the view itself.
   ===================================================================== */
SELECT n, measure, value
FROM (
  SELECT 1 AS n, 'Rows in the view' AS measure,
         COUNT(*)::text AS value
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 2, 'Distinct registrations (enrollment_pk)',
         COUNT(DISTINCT enrollment_pk)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 3, 'Distinct learners with a registration (learner_key)',
         COUNT(DISTINCT learner_key)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 4, 'Distinct program records with a registration (program_key)',
         COUNT(DISTINCT program_key)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 5, 'Distinct program names (program_name)',
         COUNT(DISTINCT program_name)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 6, 'Registrations with no learner details',
         COUNT(*) FILTER (WHERE age_flag IS NULL)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 7, 'Registrations with no program details',
         COUNT(*) FILTER (WHERE program_name IS NULL)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 8, 'Registrations with a missing signup or application date',
         COUNT(*) FILTER (WHERE signup_dt IS NULL OR application_dt IS NULL)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 9, 'Earliest and latest signup date',
         MIN(signup_dt)::text || ' to ' || MAX(signup_dt)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 10, 'Earliest and latest application date',
         MIN(application_dt)::text || ' to ' || MAX(application_dt)::text
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 11, 'Applications dated before signup',
         COUNT(*) FILTER (WHERE application_dt < signup_dt)::text
  FROM clean.integrated_enrollments
) t
ORDER BY n;
