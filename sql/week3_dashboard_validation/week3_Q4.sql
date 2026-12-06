-- W3-Q4: Zero observed activity versus missing data
-- "Zero observed activity" = the record exists but has no registration.
-- "Missing or unusable data" = a registration exists but a field is blank or invalid.
WITH m AS (
  SELECT 1 AS ord, 'Zero observed activity' AS category,
         'Program records with no registration' AS measure,
         (SELECT COUNT(*) FROM clean.organization_programs p
          WHERE NOT EXISTS (SELECT 1 FROM clean.registration_enrollments r
                            WHERE r.program_key = p.program_key)) AS value,
         (SELECT COUNT(*) FROM clean.organization_programs) AS out_of,
         'program records' AS counted_out_of
  UNION ALL
  SELECT 2, 'Zero observed activity', 'Program names with no registration at all',
         (SELECT COUNT(*) FROM (SELECT program_name FROM clean.organization_programs p
                                GROUP BY program_name
                                HAVING NOT EXISTS (SELECT 1 FROM clean.registration_enrollments r
                                                   JOIN clean.organization_programs q
                                                     ON q.program_key = r.program_key
                                                   WHERE q.program_name = p.program_name)) z),
         (SELECT COUNT(DISTINCT program_name) FROM clean.organization_programs),
         'program names'
  UNION ALL
  SELECT 3, 'Zero observed activity', 'Learners with no registration',
         (SELECT COUNT(*) FROM clean.learners_demographics l
          WHERE NOT EXISTS (SELECT 1 FROM clean.registration_enrollments r
                            WHERE r.learner_key = l.learner_key)),
         (SELECT COUNT(*) FROM clean.learners_demographics),
         'learners'
  UNION ALL
  SELECT 4, 'Missing or unusable data', 'No outcome recorded (completion status N/A)',
         COUNT(*) FILTER (WHERE completion_status_clean = 'N/A'),
         COUNT(*), 'registrations'
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 5, 'Missing or unusable data', 'Gender blank (shown as Missing)',
         COUNT(*) FILTER (WHERE gender_clean IS NULL), COUNT(*), 'registrations'
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 6, 'Missing or unusable data', 'No valid age',
         COUNT(*) FILTER (WHERE age_clean IS NULL), COUNT(*), 'registrations'
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 7, 'Missing or unusable data', 'Match confidence blank',
         COUNT(*) FILTER (WHERE match_confidence_clean IS NULL), COUNT(*), 'registrations'
  FROM clean.integrated_enrollments
  UNION ALL
  SELECT 8, 'Missing or unusable data', 'Application dated before sign-up (negative lead time)',
         COUNT(*) FILTER (WHERE lead_time_flag = 'negative'), COUNT(*), 'registrations'
  FROM clean.integrated_enrollments
)
SELECT category, measure, value, out_of, counted_out_of,
       ROUND(100.0 * value / out_of, 1) AS pct
FROM m
ORDER BY ord;
