-- W3-Q5a: Last 7 days, daily sign-ups and applications (reference date 8 April 2026)
-- Window: 2 to 8 April 2026. 1 April is pulled in only so LAG() has a previous day for 2 April.
WITH ref AS (SELECT DATE '2026-04-08' AS ref_date),
days AS (
  SELECT d::date AS day, ref.ref_date
  FROM ref, generate_series(ref.ref_date - 7, ref.ref_date, INTERVAL '1 day') AS d
),
s AS (SELECT signup_dt AS day, COUNT(DISTINCT enrollment_pk) AS n
      FROM clean.integrated_enrollments GROUP BY signup_dt),
a AS (SELECT application_dt AS day, COUNT(DISTINCT enrollment_pk) AS n
      FROM clean.integrated_enrollments GROUP BY application_dt),
daily AS (
  SELECT d.day, d.ref_date,
         COALESCE(s.n, 0) AS signups,
         COALESCE(a.n, 0) AS applications
  FROM days d
  LEFT JOIN s ON s.day = d.day
  LEFT JOIN a ON a.day = d.day
),
lagged AS (
  SELECT day, ref_date, signups, applications,
         LAG(signups)      OVER (ORDER BY day) AS signups_prev_day,
         LAG(applications) OVER (ORDER BY day) AS applications_prev_day
  FROM daily
),
rows_out AS (
  SELECT 1 AS grp, day AS sort_key, TO_CHAR(day, 'Dy DD Mon YYYY') AS period,
         signups, signups_prev_day, signups - signups_prev_day AS signups_change,
         applications, applications_prev_day, applications - applications_prev_day AS applications_change
  FROM lagged
  WHERE day > ref_date - 7
  UNION ALL
  SELECT 2, NULL, 'TOTAL last 7 days', SUM(signups), NULL, NULL, SUM(applications), NULL, NULL
  FROM lagged WHERE day > ref_date - 7
)
SELECT period, signups, signups_prev_day, signups_change,
       applications, applications_prev_day, applications_change
FROM rows_out
ORDER BY grp, sort_key;
