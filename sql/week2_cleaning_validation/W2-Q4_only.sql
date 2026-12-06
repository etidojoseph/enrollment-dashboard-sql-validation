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
