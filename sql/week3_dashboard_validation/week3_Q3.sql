-- W3-Q3: Program profile by program_name (sign-ups, outcomes, completion rate, length)
SELECT
  COALESCE(program_name, 'ALL PROGRAMS')                              AS program_name,
  COUNT(DISTINCT enrollment_pk)                                       AS registrations,
  COUNT(DISTINCT learner_key)                                         AS learners,
  COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')      AS completed,
  COUNT(*) FILTER (WHERE completion_status_clean = 'In Progress')    AS in_progress,
  COUNT(*) FILTER (WHERE completion_status_clean = 'Dropped Out')    AS dropped_out,
  COUNT(*) FILTER (WHERE completion_status_clean = 'N/A')            AS no_outcome,
  COUNT(*) FILTER (WHERE completion_status_clean IN
                   ('Completed','In Progress','Dropped Out'))        AS recorded_outcomes,
  ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')
        / NULLIF(COUNT(*) FILTER (WHERE completion_status_clean IN
                   ('Completed','In Progress','Dropped Out')), 0), 1) AS completion_rate_pct,
  ROUND(AVG(duration_weeks_clean), 1)                                 AS avg_weeks
FROM clean.integrated_enrollments
GROUP BY ROLLUP (program_name)
ORDER BY (program_name IS NULL), registrations DESC;
