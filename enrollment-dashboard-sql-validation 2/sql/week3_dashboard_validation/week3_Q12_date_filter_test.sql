/* W3-Q12: Date filter test on the dashboard (Page 1)
   With the date range control set to 2 to 8 April 2026, Page 1 should show the same
   values as this query. Source: clean.integrated_enrollments (one row = one registration).
   EXPECTED: registrations 248, learners 248, recorded outcomes 109, completion rate 42.2, median lead time 7 */
SELECT COUNT(DISTINCT enrollment_pk) AS registrations,
       COUNT(DISTINCT learner_key)   AS learners,
       COUNT(*) FILTER (WHERE completion_status_clean IN ('Completed','In Progress','Dropped Out')) AS recorded_outcomes,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')
         / NULLIF(COUNT(*) FILTER (WHERE completion_status_clean IN ('Completed','In Progress','Dropped Out')), 0), 1) AS completion_rate_pct,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lead_time_days_clean)
         FILTER (WHERE lead_time_flag IN ('after_signup','same_day')) AS median_lead_time_days
FROM clean.integrated_enrollments
WHERE signup_dt BETWEEN DATE '2026-04-02' AND DATE '2026-04-08';
