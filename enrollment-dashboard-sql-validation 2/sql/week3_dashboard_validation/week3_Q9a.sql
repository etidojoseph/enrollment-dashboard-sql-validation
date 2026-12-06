-- W3-Q9a: Participation and completion by age band, gender and degree level
-- Source: clean.integrated_enrollments (one row = one registration)
-- completion_rate_pct = Completed / (Completed + In Progress + Dropped Out); N/A outcomes are excluded from the rate
WITH d AS (
  SELECT 1 AS dim_ord, 'Age band' AS dimension,
         CASE WHEN age_clean IS NULL THEN 'No valid age'
              WHEN age_clean < 18 THEN 'Under 18' WHEN age_clean <= 21 THEN '18 to 21'
              WHEN age_clean <= 25 THEN '22 to 25' WHEN age_clean <= 30 THEN '26 to 30'
              ELSE 'Over 30' END AS grp,
         CASE WHEN age_clean IS NULL THEN 6 WHEN age_clean < 18 THEN 1 WHEN age_clean <= 21 THEN 2
              WHEN age_clean <= 25 THEN 3 WHEN age_clean <= 30 THEN 4 ELSE 5 END AS grp_ord,
         enrollment_pk, completion_status_clean AS s
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 2, 'Gender', COALESCE(NULLIF(gender_clean, ''), 'Missing'),
         CASE WHEN NULLIF(gender_clean, '') IS NULL THEN 9 ELSE 0 END, enrollment_pk, completion_status_clean
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 3, 'Degree level', degree_level_clean, 0, enrollment_pk, completion_status_clean
  FROM clean.integrated_enrollments
)
SELECT dimension, grp AS "group",
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM clean.integrated_enrollments), 1) AS pct_of_all,
       COUNT(*) FILTER (WHERE s IN ('Completed','In Progress','Dropped Out')) AS recorded_outcomes,
       COUNT(*) FILTER (WHERE s = 'Completed') AS completed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE s = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE s IN ('Completed','In Progress','Dropped Out')), 0), 1) AS completion_rate_pct
FROM d
GROUP BY dim_ord, dimension, grp, grp_ord
ORDER BY dim_ord, grp_ord, registrations DESC;
