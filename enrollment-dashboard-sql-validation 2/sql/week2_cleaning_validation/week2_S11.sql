/* =====================================================================
   W2-Q36: ADVANCED SQL (A joins, B subqueries, C conditional aggregation, D window functions)
   Run each part on its own. Read-only: nothing is created or changed.
   ===================================================================== */

/* ---------- Part A1: join audit (verified keys, duplication, unmatched records) ---------- */
WITH j AS (
    SELECT r.enrollment_pk, l.learner_key AS matched_learner, p.program_key AS matched_program
    FROM clean.registrations r
    LEFT JOIN clean.learners l ON l.learner_key = r.learner_key
    LEFT JOIN clean.programs p ON p.program_key = r.program_key
)
SELECT n, measure, value
FROM (
    SELECT 1 AS n, 'Registrations (base table)' AS measure, (SELECT COUNT(*) FROM clean.registrations) AS value
    UNION ALL SELECT 2, 'Rows after joining learners and programs', COUNT(*) FROM j
    UNION ALL SELECT 3, 'Distinct enrollment IDs after the joins', COUNT(DISTINCT enrollment_pk) FROM j
    UNION ALL SELECT 4, 'Registrations with no matching learner', COUNT(*) FILTER (WHERE matched_learner IS NULL) FROM j
    UNION ALL SELECT 5, 'Registrations with no matching program', COUNT(*) FILTER (WHERE matched_program IS NULL) FROM j
    UNION ALL SELECT 6, 'Learners with no registration (anti-join)',
           (SELECT COUNT(*) FROM clean.learners l LEFT JOIN clean.registrations r ON r.learner_key = l.learner_key WHERE r.enrollment_pk IS NULL)
    UNION ALL SELECT 7, 'Programs with no registration (anti-join)',
           (SELECT COUNT(*) FROM clean.programs p LEFT JOIN clean.registrations r ON r.program_key = p.program_key WHERE r.enrollment_pk IS NULL)
) a
ORDER BY n;

/* ---------- Part A2: three-table join, registrations by program category and learner gender ---------- */
SELECT p.program_category,
       COUNT(*)                                          AS registrations,
       COUNT(DISTINCT r.learner_key)                     AS distinct_learners,
       COUNT(*) FILTER (WHERE l.gender_group = 'Female')  AS female,
       COUNT(*) FILTER (WHERE l.gender_group = 'Male')    AS male,
       COUNT(*) FILTER (WHERE l.gender_group = 'Other')   AS other,
       COUNT(*) FILTER (WHERE l.gender_group = 'Unknown') AS unknown
FROM clean.registrations r
JOIN clean.learners l ON l.learner_key = r.learner_key
JOIN clean.programs p ON p.program_key = r.program_key
GROUP BY p.program_category
ORDER BY registrations DESC;

/* ---------- Part B1: each program name against the overall completion rate ---------- */
WITH per_program AS (
    SELECT p.program_name,
           COUNT(*) FILTER (WHERE r.completion_status IN ('Completed','In Progress','Dropped Out')) AS with_outcome,
           COUNT(*) FILTER (WHERE r.completion_status = 'Completed')                                AS completed
    FROM clean.registrations r
    JOIN clean.programs p ON p.program_key = r.program_key
    GROUP BY p.program_name
)
SELECT program_name,
       with_outcome,
       completed,
       ROUND(100.0 * completed / NULLIF(with_outcome, 0), 1) AS completion_rate_pct,
       (SELECT ROUND(100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
                     / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','In Progress','Dropped Out')), 0), 1)
        FROM clean.registrations)                             AS overall_rate_pct,
       ROUND(100.0 * completed / NULLIF(with_outcome, 0)
             - (SELECT 100.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
                       / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','In Progress','Dropped Out')), 0)
                FROM clean.registrations), 1)                 AS points_vs_overall,
       CASE WHEN 1.0 * completed / NULLIF(with_outcome, 0)
                 > (SELECT 1.0 * COUNT(*) FILTER (WHERE completion_status = 'Completed')
                           / NULLIF(COUNT(*) FILTER (WHERE completion_status IN ('Completed','In Progress','Dropped Out')), 0)
                    FROM clean.registrations)
            THEN 'Above overall' ELSE 'At or below overall' END AS position
FROM per_program
ORDER BY points_vs_overall DESC;

/* ---------- Part B2: learners and programs compared with an average (subqueries) ---------- */
SELECT n, measure, value
FROM (
    SELECT 1 AS n, 'Learners with at least one registration' AS measure,
           (SELECT COUNT(*) FROM clean.learners WHERE has_registration)::numeric AS value
    UNION ALL SELECT 2, 'Average registrations per registered learner',
           (SELECT ROUND(AVG(registration_count), 2) FROM clean.learners WHERE has_registration)
    UNION ALL SELECT 3, 'Learners with more registrations than that average',
           (SELECT COUNT(*) FROM clean.learners
            WHERE registration_count > (SELECT AVG(registration_count) FROM clean.learners WHERE has_registration))
    UNION ALL SELECT 4, 'Most registrations by one learner',
           (SELECT MAX(registration_count) FROM clean.learners)
    UNION ALL SELECT 5, 'Programs with at least one registration',
           (SELECT COUNT(*) FROM clean.programs WHERE has_registration)
    UNION ALL SELECT 6, 'Average registrations per registered program',
           (SELECT ROUND(AVG(registration_count), 2) FROM clean.programs WHERE has_registration)
    UNION ALL SELECT 7, 'Programs with more registrations than that average',
           (SELECT COUNT(*) FROM clean.programs
            WHERE registration_count > (SELECT AVG(registration_count) FROM clean.programs WHERE has_registration))
) b
ORDER BY n;

/* ---------- Part C1: application status counts by program category (conditional aggregation) ---------- */
SELECT COALESCE(p.program_category, 'All categories') AS program_category,
       COUNT(*)                                                      AS registrations,
       COUNT(*) FILTER (WHERE r.application_status = 'Applied')      AS applied,
       COUNT(*) FILTER (WHERE r.application_status = 'Pending')      AS pending,
       COUNT(*) FILTER (WHERE r.application_status = 'Accepted')     AS accepted,
       COUNT(*) FILTER (WHERE r.application_status = 'Enrolled')     AS enrolled,
       COUNT(*) FILTER (WHERE r.application_status = 'Rejected')     AS rejected,
       COUNT(*) FILTER (WHERE r.application_status = 'Withdrawn')    AS withdrawn,
       COUNT(*) FILTER (WHERE r.application_status = 'Completed')    AS completed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE r.application_status = 'Enrolled') / COUNT(*), 1) AS enrolled_pct
FROM clean.registrations r
JOIN clean.programs p ON p.program_key = r.program_key
GROUP BY ROLLUP (p.program_category)
ORDER BY GROUPING(p.program_category), registrations DESC;

/* ---------- Part C2: completion outcomes by program category ---------- */
SELECT COALESCE(p.program_category, 'All categories') AS program_category,
       COUNT(*) FILTER (WHERE r.completion_status = 'Not applicable') AS not_applicable,
       COUNT(*) FILTER (WHERE r.completion_status = 'In Progress')    AS in_progress,
       COUNT(*) FILTER (WHERE r.completion_status = 'Completed')      AS completed,
       COUNT(*) FILTER (WHERE r.completion_status = 'Dropped Out')    AS dropped_out,
       ROUND(100.0 * COUNT(*) FILTER (WHERE r.completion_status = 'Completed')
             / NULLIF(COUNT(*) FILTER (WHERE r.completion_status IN ('Completed','In Progress','Dropped Out')), 0), 1) AS completion_rate_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE r.completion_status = 'Dropped Out')
             / NULLIF(COUNT(*) FILTER (WHERE r.completion_status IN ('Completed','In Progress','Dropped Out')), 0), 1) AS dropout_rate_pct
FROM clean.registrations r
JOIN clean.programs p ON p.program_key = r.program_key
GROUP BY ROLLUP (p.program_category)
ORDER BY GROUPING(p.program_category), completion_rate_pct DESC;

/* ---------- Part D1: quarter over quarter, signups and completion rate (LAG) ---------- */
WITH q AS (
    SELECT date_trunc('quarter', signup_date)::date AS quarter_start,
           COUNT(*) AS signups,
           COUNT(*) FILTER (WHERE completion_status = 'Completed') AS completed,
           COUNT(*) FILTER (WHERE completion_status IN ('Completed','In Progress','Dropped Out')) AS with_outcome
    FROM clean.registrations
    GROUP BY 1
),
r AS (
    SELECT quarter_start, signups,
           ROUND(100.0 * completed / NULLIF(with_outcome, 0), 1) AS completion_rate_pct,
           LAG(signups) OVER (ORDER BY quarter_start) AS prev_signups,
           LAG(ROUND(100.0 * completed / NULLIF(with_outcome, 0), 1)) OVER (ORDER BY quarter_start) AS prev_rate
    FROM q
)
SELECT to_char(quarter_start, 'YYYY') || ' Q' || to_char(quarter_start, 'Q') AS quarter,
       signups,
       prev_signups,
       signups - prev_signups AS change,
       ROUND(100.0 * (signups - prev_signups) / NULLIF(prev_signups, 0), 1) AS change_pct,
       completion_rate_pct,
       ROUND(completion_rate_pct - prev_rate, 1) AS rate_change_points,
       CASE WHEN quarter_start = (SELECT MIN(quarter_start) FROM q) THEN 'Partial quarter, data starts in the quarter'
            WHEN quarter_start = (SELECT MAX(quarter_start) FROM q) THEN 'Partial quarter, data ends in the quarter'
            ELSE '' END AS note
FROM r
ORDER BY quarter_start;

/* ---------- Part D2: program rank and share inside its category (PARTITION BY) ---------- */
WITH per_program AS (
    SELECT p.program_category, p.program_name, COUNT(*) AS registrations
    FROM clean.registrations r
    JOIN clean.programs p ON p.program_key = r.program_key
    GROUP BY p.program_category, p.program_name
)
SELECT program_category,
       program_name,
       registrations,
       RANK() OVER (PARTITION BY program_category ORDER BY registrations DESC) AS rank_in_category,
       ROUND(100.0 * registrations / SUM(registrations) OVER (PARTITION BY program_category), 1) AS share_of_category_pct,
       ROUND(100.0 * registrations / SUM(registrations) OVER (), 1) AS share_of_all_pct
FROM per_program
ORDER BY program_category, rank_in_category;
