-- W3-Q6a: Quarterly sign-ups and completions (by sign-up quarter), with LAG()
-- Data window: first to last sign-up date (1 Sep 2023 to 8 Apr 2026).
-- A quarter is "Full" only if it sits completely inside that window.
WITH win AS (
  SELECT MIN(signup_dt) AS first_d, MAX(signup_dt) AS last_d
  FROM clean.integrated_enrollments
),
qs AS (
  SELECT q::date AS q_start, (q + INTERVAL '3 months - 1 day')::date AS q_end,
         GREATEST(q::date, w.first_d) AS cov_start,
         LEAST((q + INTERVAL '3 months - 1 day')::date, w.last_d) AS cov_end
  FROM win w,
       generate_series(DATE_TRUNC('quarter', w.first_d), DATE_TRUNC('quarter', w.last_d), INTERVAL '3 months') AS q
),
agg AS (
  SELECT DATE_TRUNC('quarter', signup_dt)::date AS q_start,
         COUNT(DISTINCT enrollment_pk) AS signups,
         COUNT(*) FILTER (WHERE completion_status_clean = 'Completed') AS completed,
         COUNT(*) FILTER (WHERE completion_status_clean IN ('Completed','In Progress','Dropped Out')) AS recorded
  FROM clean.integrated_enrollments
  GROUP BY 1
),
q AS (
  SELECT qs.q_start,
         (qs.cov_end - qs.cov_start + 1)  AS days_covered,
         (qs.q_end - qs.q_start + 1)      AS days_in_quarter,
         COALESCE(agg.signups, 0) AS signups, COALESCE(agg.completed, 0) AS completed,
         COALESCE(agg.recorded, 0) AS recorded
  FROM qs LEFT JOIN agg ON agg.q_start = qs.q_start
),
lagged AS (
  SELECT *,
         LAG(signups) OVER (ORDER BY q_start) AS signups_prev_quarter,
         LAG(days_covered = days_in_quarter) OVER (ORDER BY q_start) AS prev_is_full
  FROM q
)
SELECT TO_CHAR(q_start, '"Q"Q YYYY') AS quarter,
       CASE WHEN days_covered < days_in_quarter
            THEN 'Partial (' || days_covered || ' of ' || days_in_quarter || ' days)'
            ELSE 'Full quarter' END AS coverage,
       signups, signups_prev_quarter,
       CASE WHEN signups_prev_quarter IS NULL THEN 'n/a (first quarter)'
            WHEN days_covered < days_in_quarter OR NOT prev_is_full THEN 'Not comparable (partial quarter)'
            WHEN signups_prev_quarter = 0 THEN 'Undefined (previous is 0)'
            ELSE TO_CHAR(ROUND(100.0 * (signups - signups_prev_quarter) / signups_prev_quarter, 1), 'FM990.0') || '%'
       END AS signups_change_pct,
       ROUND(1.0 * signups / days_covered, 1) AS signups_per_day,
       completed, recorded,
       ROUND(100.0 * completed / NULLIF(recorded, 0), 1) AS completion_rate_pct
FROM lagged
ORDER BY q_start;
