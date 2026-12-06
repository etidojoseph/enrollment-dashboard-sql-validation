-- W3-Q2b: Where does the length variation come from?
SELECT '1. program names' AS measure, COUNT(DISTINCT program_name)::text AS value
FROM clean.integrated_enrollments
UNION ALL
SELECT '2. program names with more than one length', COUNT(*)::text
FROM (SELECT program_name FROM clean.integrated_enrollments
      GROUP BY program_name HAVING COUNT(DISTINCT duration_weeks_clean) > 1) a
UNION ALL
SELECT '3. program records (program_key)', COUNT(DISTINCT program_key)::text
FROM clean.integrated_enrollments
UNION ALL
SELECT '4. program records with more than one length', COUNT(*)::text
FROM (SELECT program_key FROM clean.integrated_enrollments
      GROUP BY program_key HAVING COUNT(DISTINCT duration_weeks_clean) > 1) b
UNION ALL
SELECT '5. registrations with no length', COUNT(*)::text
FROM clean.integrated_enrollments WHERE duration_weeks_clean IS NULL
UNION ALL
SELECT '6. registrations at ' || duration_weeks_clean || ' weeks', COUNT(*)::text
FROM clean.integrated_enrollments
WHERE duration_weeks_clean IS NOT NULL
GROUP BY duration_weeks_clean
ORDER BY 1;
