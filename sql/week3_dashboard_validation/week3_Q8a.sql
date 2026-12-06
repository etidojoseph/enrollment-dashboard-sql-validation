-- W3-Q8a: Application status and completion status distributions
-- Source: clean.integrated_enrollments (one row = one registration)
WITH r AS (
  SELECT 'Application status' AS measure,
         COALESCE(application_status_clean, 'ALL REGISTRATIONS') AS category,
         COUNT(*) AS registrations
  FROM clean.integrated_enrollments
  GROUP BY ROLLUP (application_status_clean)
  UNION ALL
  SELECT 'Completion status',
         COALESCE(completion_status_clean, 'ALL REGISTRATIONS'),
         COUNT(*)
  FROM clean.integrated_enrollments
  GROUP BY ROLLUP (completion_status_clean)
)
SELECT measure, category, registrations,
       ROUND(100.0 * registrations / (SELECT COUNT(*) FROM clean.integrated_enrollments), 1) AS pct_of_all
FROM r
ORDER BY measure DESC, (category = 'ALL REGISTRATIONS'), registrations DESC;
