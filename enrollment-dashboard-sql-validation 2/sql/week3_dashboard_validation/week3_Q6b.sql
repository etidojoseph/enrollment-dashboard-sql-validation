-- W3-Q6b: Quarterly applications (by application quarter), with LAG()
-- The data holds registrations signed up between 1 Sep 2023 and 8 Apr 2026, so applications
-- dated after 8 Apr 2026 are incomplete (later registrations are not in the data).
-- A quarter is "Full" only if it starts after the first application date and ends on or before 8 Apr 2026.
WITH win AS (
  SELECT MIN(application_dt) AS first_app, MAX(application_dt) AS last_app,
         MAX(signup_dt) AS cutoff
  FROM clean.integrated_enrollments
),
qs AS (
  SELECT q::date AS q_start, (q + INTERVAL '3 months - 1 day')::date AS q_end, w.first_app, w.cutoff
  FROM win w,
       generate_series(DATE_TRUNC('quarter', w.first_app), DATE_TRUNC('quarter', w.last_app), INTERVAL '3 months') AS q
),
agg AS (
  SELECT DATE_TRUNC('quarter', application_dt)::date AS q_start,
         COUNT(DISTINCT enrollment_pk) AS applications
  FROM clean.integrated_enrollments
  GROUP BY 1
),
q AS (
  SELECT qs.q_start, qs.q_end, qs.first_app, qs.cutoff,
         COALESCE(agg.applications, 0) AS applications,
         (qs.q_start >= qs.first_app AND qs.q_end <= qs.cutoff) AS is_full
  FROM qs LEFT JOIN agg ON agg.q_start = qs.q_start
),
lagged AS (
  SELECT *,
         LAG(applications) OVER (ORDER BY q_start) AS applications_prev_quarter,
         LAG(is_full)      OVER (ORDER BY q_start) AS prev_is_full
  FROM q
)
SELECT TO_CHAR(q_start, '"Q"Q YYYY') AS quarter,
       CASE WHEN is_full THEN 'Full quarter'
            WHEN q_start < first_app THEN 'Partial (data starts ' || TO_CHAR(first_app, 'DD Mon YYYY') || ')'
            ELSE 'Partial (sign-ups after ' || TO_CHAR(cutoff, 'DD Mon YYYY') || ' not in data)' END AS coverage,
       applications, applications_prev_quarter,
       CASE WHEN applications_prev_quarter IS NULL THEN 'n/a (first quarter)'
            WHEN NOT is_full OR NOT prev_is_full THEN 'Not comparable (partial quarter)'
            WHEN applications_prev_quarter = 0 THEN 'Undefined (previous is 0)'
            ELSE TO_CHAR(ROUND(100.0 * (applications - applications_prev_quarter) / applications_prev_quarter, 1), 'FM990.0') || '%'
       END AS applications_change_pct
FROM lagged
ORDER BY q_start;
