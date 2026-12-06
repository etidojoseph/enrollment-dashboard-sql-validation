/* =====================================================================
   W2-Q37: REGISTRATION COVERAGE BY GROUP
   Is the share of learners and programs with no observed registration
   similar in every group? Read-only.
   ===================================================================== */
SELECT entity, dimension, value, total_rows, with_registration,
       total_rows - with_registration AS no_observed_registration,
       ROUND(100.0 * with_registration / total_rows, 1) AS pct_with_registration
FROM (
    SELECT 'learners' AS entity, 'gender_group' AS dimension, gender_group AS value,
           COUNT(*) AS total_rows, COUNT(*) FILTER (WHERE has_registration) AS with_registration
    FROM clean.learners GROUP BY gender_group
    UNION ALL
    SELECT 'learners', 'degree_level', degree_level, COUNT(*), COUNT(*) FILTER (WHERE has_registration)
    FROM clean.learners GROUP BY degree_level
    UNION ALL
    SELECT 'learners', 'home_country_group', home_country_group, COUNT(*), COUNT(*) FILTER (WHERE has_registration)
    FROM clean.learners GROUP BY home_country_group
    UNION ALL
    SELECT 'programs', 'program_category', program_category, COUNT(*), COUNT(*) FILTER (WHERE has_registration)
    FROM clean.programs GROUP BY program_category
    UNION ALL
    SELECT 'programs', 'funding_group', funding_group, COUNT(*), COUNT(*) FILTER (WHERE has_registration)
    FROM clean.programs GROUP BY funding_group
    UNION ALL
    SELECT 'programs', 'host_country', host_country, COUNT(*), COUNT(*) FILTER (WHERE has_registration)
    FROM clean.programs GROUP BY host_country
) x
ORDER BY entity DESC, dimension, pct_with_registration DESC;
