-- W3-Q10a: Funding category by host country (categories only, no money amounts)
-- Source: clean.integrated_enrollments (one row = one registration)
SELECT COALESCE(host_country, 'ALL HOST COUNTRIES') AS host_country,
       COUNT(*) AS registrations,
       COUNT(*) FILTER (WHERE funding_category_clean = 'Fully Funded')         AS fully_funded,
       COUNT(*) FILTER (WHERE funding_category_clean = 'Partial Scholarship')  AS partial_scholarship,
       COUNT(*) FILTER (WHERE funding_category_clean = 'Self-Funded')          AS self_funded,
       ROUND(100.0 * COUNT(*) FILTER (WHERE funding_category_clean = 'Fully Funded')        / COUNT(*), 1) AS pct_fully_funded,
       ROUND(100.0 * COUNT(*) FILTER (WHERE funding_category_clean = 'Partial Scholarship') / COUNT(*), 1) AS pct_partial,
       ROUND(100.0 * COUNT(*) FILTER (WHERE funding_category_clean = 'Self-Funded')         / COUNT(*), 1) AS pct_self_funded
FROM clean.integrated_enrollments
GROUP BY ROLLUP (host_country)
ORDER BY (host_country IS NULL), registrations DESC, host_country;
