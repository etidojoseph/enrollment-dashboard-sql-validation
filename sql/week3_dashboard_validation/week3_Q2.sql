-- W3-Q2: Is program length consistent within each program_name?
SELECT
  program_name,
  COUNT(*)                                   AS registrations,
  COUNT(DISTINCT duration_weeks_clean)       AS distinct_durations,
  MIN(duration_weeks_clean)                  AS min_weeks,
  MAX(duration_weeks_clean)                  AS max_weeks,
  ROUND(AVG(duration_weeks_clean), 1)        AS avg_weeks,
  COUNT(*) FILTER (WHERE duration_weeks_clean IS NULL) AS no_duration
FROM clean.integrated_enrollments
GROUP BY program_name
ORDER BY distinct_durations DESC, program_name;
