-- W3-Q5b: Last 6 months, monthly sign-ups and applications (reference date 8 April 2026)
-- Window: 9 October 2025 to 8 April 2026. October 2025 and April 2026 are partial months.
WITH ref AS (SELECT DATE '2026-04-08' AS ref_date),
win AS (SELECT (ref_date - INTERVAL '6 months' + INTERVAL '1 day')::date AS start_date, ref_date FROM ref),
months AS (
  SELECT m::date AS month_start,
         GREATEST(m::date, w.start_date) AS first_day,
         LEAST((m + INTERVAL '1 month - 1 day')::date, w.ref_date) AS last_day
  FROM win w,
       generate_series(DATE_TRUNC('month', w.start_date), DATE_TRUNC('month', w.ref_date), INTERVAL '1 month') AS m
),
s AS (SELECT DATE_TRUNC('month', signup_dt)::date AS month_start, COUNT(DISTINCT enrollment_pk) AS n
      FROM clean.integrated_enrollments, win
      WHERE signup_dt BETWEEN win.start_date AND win.ref_date GROUP BY 1),
a AS (SELECT DATE_TRUNC('month', application_dt)::date AS month_start, COUNT(DISTINCT enrollment_pk) AS n
      FROM clean.integrated_enrollments, win
      WHERE application_dt BETWEEN win.start_date AND win.ref_date GROUP BY 1),
monthly AS (
  SELECT mo.month_start, (mo.last_day - mo.first_day + 1) AS days_covered,
         (DATE_PART('days', (mo.month_start + INTERVAL '1 month') - mo.month_start))::int AS days_in_month,
         COALESCE(s.n, 0) AS signups, COALESCE(a.n, 0) AS applications
  FROM months mo
  LEFT JOIN s ON s.month_start = mo.month_start
  LEFT JOIN a ON a.month_start = mo.month_start
),
lagged AS (
  SELECT *,
         LAG(signups)      OVER (ORDER BY month_start) AS signups_prev_month,
         LAG(applications) OVER (ORDER BY month_start) AS applications_prev_month,
         LAG(days_covered = days_in_month) OVER (ORDER BY month_start) AS prev_is_full
  FROM monthly
)
SELECT TO_CHAR(month_start, 'Mon YYYY') AS month,
       CASE WHEN days_covered < days_in_month THEN 'Partial (' || days_covered || ' of ' || days_in_month || ' days)'
            ELSE 'Full month' END AS coverage,
       signups, signups_prev_month,
       CASE WHEN signups_prev_month IS NULL THEN 'n/a (first month)'
            WHEN days_covered < days_in_month OR NOT prev_is_full THEN 'Not comparable (partial month)'
            WHEN signups_prev_month = 0 THEN 'Undefined (previous is 0)'
            ELSE TO_CHAR(ROUND(100.0 * (signups - signups_prev_month) / signups_prev_month, 1), 'FM990.0') || '%' END AS signups_change_pct,
       ROUND(1.0 * signups / days_covered, 1) AS signups_per_day,
       applications, applications_prev_month,
       CASE WHEN applications_prev_month IS NULL THEN 'n/a (first month)'
            WHEN days_covered < days_in_month OR NOT prev_is_full THEN 'Not comparable (partial month)'
            WHEN applications_prev_month = 0 THEN 'Undefined (previous is 0)'
            ELSE TO_CHAR(ROUND(100.0 * (applications - applications_prev_month) / applications_prev_month, 1), 'FM990.0') || '%' END AS applications_change_pct,
       ROUND(1.0 * applications / days_covered, 1) AS applications_per_day
FROM lagged
ORDER BY month_start;
