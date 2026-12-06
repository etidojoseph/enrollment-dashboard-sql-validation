-- W3-Q11: Registrations and completion rate by program length (duration_weeks_clean)
SELECT
  duration_weeks_clean                                                    AS program_length_weeks,
  COUNT(DISTINCT enrollment_pk)                                           AS registrations,
  COUNT(*) FILTER (WHERE completion_status_clean IN
                   ('Completed','In Progress','Dropped Out'))             AS recorded_outcomes,
  COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')           AS completed,
  ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')
        / NULLIF(COUNT(*) FILTER (WHERE completion_status_clean IN
                   ('Completed','In Progress','Dropped Out')), 0), 1)     AS completion_rate_pct
FROM clean.integrated_enrollments
GROUP BY duration_weeks_clean
ORDER BY duration_weeks_clean;
