-- W3-Q9b: Participation and completion by home country, faculty and academic major
-- Source: clean.integrated_enrollments (one row = one registration)
-- completion_rate_pct = Completed / (Completed + In Progress + Dropped Out); N/A outcomes are excluded from the rate
WITH d AS (
  SELECT 1 AS dim_ord, 'Home country' AS dimension, home_country_clean AS grp, completion_status_clean AS s
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 2, 'Faculty', faculty_clean, completion_status_clean FROM clean.integrated_enrollments
  UNION ALL
  SELECT 3, 'Academic major', academic_major_clean, completion_status_clean FROM clean.integrated_enrollments
)
SELECT dimension, grp AS "group",
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM clean.integrated_enrollments), 1) AS pct_of_all,
       COUNT(*) FILTER (WHERE s IN ('Completed','In Progress','Dropped Out')) AS recorded_outcomes,
       COUNT(*) FILTER (WHERE s = 'Completed') AS completed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE s = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE s IN ('Completed','In Progress','Dropped Out')), 0), 1) AS completion_rate_pct
FROM d
GROUP BY dim_ord, dimension, grp
ORDER BY dim_ord, registrations DESC;
