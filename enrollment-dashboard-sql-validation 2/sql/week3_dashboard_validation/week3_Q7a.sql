-- W3-Q7a: Lead time summary (mean and median) with and without the invalid values
-- Source: clean.integrated_enrollments (one row = one registration)
WITH base AS (
  SELECT enrollment_pk, lead_time_days_clean AS d, lead_time_flag AS f
  FROM clean.integrated_enrollments
),
groups AS (
  SELECT 1 AS ord, 'Valid: applied after sign-up (1 day or more)' AS grp, d FROM base WHERE f = 'after_signup'
  UNION ALL SELECT 2, 'Valid: applied on the same day as sign-up (0 days)', d FROM base WHERE f = 'same_day'
  UNION ALL SELECT 3, 'Invalid: application date before sign-up (negative)', d FROM base WHERE f = 'negative'
  UNION ALL SELECT 4, 'SUMMARY A: all registrations (includes invalid)', d FROM base
  UNION ALL SELECT 5, 'SUMMARY B: valid only (after sign-up + same day)', d FROM base WHERE f <> 'negative'
  UNION ALL SELECT 6, 'SUMMARY C: after sign-up only (1 day or more)', d FROM base WHERE f = 'after_signup'
)
SELECT grp                                              AS group_label,
       COUNT(*)                                         AS registrations,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM base), 1) AS pct_of_all_registrations,
       MIN(d)                                           AS min_days,
       MAX(d)                                           AS max_days,
       ROUND(AVG(d), 1)                                 AS mean_days,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY d))::numeric, 1) AS median_days
FROM groups
GROUP BY ord, grp
ORDER BY ord;
