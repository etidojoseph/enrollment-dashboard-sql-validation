-- W3-Q7b: Lead time bands (valid values only), for the dashboard lead time chart
WITH valid AS (
  SELECT lead_time_days_clean AS d
  FROM clean.integrated_enrollments
  WHERE lead_time_flag <> 'negative'
),
banded AS (
  SELECT CASE WHEN d = 0 THEN 1 WHEN d <= 7 THEN 2 WHEN d <= 14 THEN 3
              WHEN d <= 30 THEN 4 WHEN d < 90 THEN 5 ELSE 6 END AS ord,
         CASE WHEN d = 0 THEN '0 days (same day)' WHEN d <= 7 THEN '1 to 7 days'
              WHEN d <= 14 THEN '8 to 14 days' WHEN d <= 30 THEN '15 to 30 days'
              WHEN d < 90 THEN '31 to 89 days' ELSE 'Exactly 90 days' END AS lead_time_band
  FROM valid
),
result AS (
  SELECT ord, lead_time_band, COUNT(*) AS registrations,
         ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_valid
  FROM banded
  GROUP BY ord, lead_time_band
  UNION ALL
  SELECT 7, 'TOTAL (valid only)', COUNT(*), 100.0 FROM valid
)
SELECT lead_time_band, registrations, pct_of_valid
FROM result
ORDER BY ord;
