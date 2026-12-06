-- W3-Q8b: Which application statuses have a recorded completion outcome?
-- Shows each application status against the four completion statuses (counts).
SELECT COALESCE(application_status_clean, 'ALL REGISTRATIONS') AS application_status,
       COUNT(*) AS registrations,
       COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')   AS completed,
       COUNT(*) FILTER (WHERE completion_status_clean = 'In Progress') AS in_progress,
       COUNT(*) FILTER (WHERE completion_status_clean = 'Dropped Out') AS dropped_out,
       COUNT(*) FILTER (WHERE completion_status_clean = 'N/A')         AS no_outcome,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status_clean = 'N/A') / COUNT(*), 1) AS pct_no_outcome
FROM clean.integrated_enrollments
GROUP BY ROLLUP (application_status_clean)
ORDER BY (application_status_clean IS NULL), registrations DESC;
