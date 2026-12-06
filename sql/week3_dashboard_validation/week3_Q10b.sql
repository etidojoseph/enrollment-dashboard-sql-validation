-- W3-Q10b: Participation and completion by funding category
-- completion_rate_pct = Completed / (Completed + In Progress + Dropped Out); N/A outcomes are excluded from the rate
SELECT COALESCE(funding_category_clean, 'ALL REGISTRATIONS') AS funding_category,
       COUNT(*) AS registrations,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM clean.integrated_enrollments), 1) AS pct_of_all,
       COUNT(*) FILTER (WHERE completion_status_clean IN ('Completed','In Progress','Dropped Out')) AS recorded_outcomes,
       COUNT(*) FILTER (WHERE completion_status_clean = 'Completed') AS completed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status_clean = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE completion_status_clean IN ('Completed','In Progress','Dropped Out')), 0), 1) AS completion_rate_pct
FROM clean.integrated_enrollments
GROUP BY ROLLUP (funding_category_clean)
ORDER BY (funding_category_clean IS NULL), registrations DESC;
