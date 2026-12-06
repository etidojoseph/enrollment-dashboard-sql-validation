# Enrollment Dashboard and SQL Validation

An interactive Looker Studio dashboard on 36,998 learner program registrations, with every dashboard number checked against PostgreSQL queries.

Built as part of the Excelerate Data Visualization Associate virtual internship (Team 2), December 2026.

**Live dashboard (view only):** https://datastudio.google.com/reporting/6a22ac6f-237f-4713-9fa5-068ab2b55f66

## Project goal

Turn three raw enrollment tables into one clean view, build a dashboard that shows who completes the programs, and prove every figure with SQL.

## Data

- One integrated view, `clean.integrated_enrollments`: 36,998 rows (one per registration), 23 columns, 21,799 unique learners, 40 programs.
- Built from three source tables (registrations, learner demographics, program details) after ID matching, date conversion and category cleaning.
- The raw data is not included in this repository.

## Dashboard (5 pages)

1. Overview: five KPI cards, completion and application status
2. Program Performance: completion by program, length and funding
3. Learner Demographics: age band, gender, degree level
4. Fields of Study and Faculty
5. Trends and Lead Time: daily, monthly and quarterly sign-ups, lead time bands

Every page has filters (date range, program, host country, funding, age band, application status).

## KPIs

| KPI | Definition | Value |
|---|---|---|
| Total Registrations | Distinct registrations | 36,998 |
| Unique Learners | Distinct learners | 21,799 |
| Recorded Outcomes | Completed + In Progress + Dropped Out | 16,651 |
| Program Completion Rate | Completed / Recorded Outcomes | 40.3% (6,717 / 16,651) |
| Median Lead Time | Median days from sign-up to application, valid values only | 7 days |

## SQL techniques

Conditional aggregation (`COUNT ... FILTER`), CTEs and `generate_series` for time series, window functions (`LAG`) for period change, `PERCENTILE_CONT` for the median, `ROLLUP` for totals, and a join check that confirms one row per registration.

## Key findings

- Completion is about 40% across most groups (programs range from 34.7% to 44.7%). The gaps were not statistically tested.
- 55% of registrations (20,347) have no recorded outcome. They are excluded from the completion rate, not treated as dropouts.
- 4,073 applications marked Completed have no outcome recorded.
- 3,051 lead times are exactly 90 days, with no values between 31 and 89.
- Full quarters are steady at 3,493 to 3,627 sign-ups.

## Refresh test

A marked test row was added to the hosted database, the dashboard was refreshed (36,998 to 36,999), the row was deleted and the dashboard was refreshed again (back to 36,998). See `screenshots/refresh_test/`.

## Repository contents

- `FULL_WRITEUP.md`: the full write-up (design, KPIs, validation, findings, recommendations)

- `sql/week2_cleaning_validation/`: cleaning and validation queries
- `sql/week3_dashboard_validation/`: queries Q1 to Q12 matching each dashboard chart and KPI
- `screenshots/`: dashboard pages, SQL results and refresh test

## Limitations

Counts are registrations, not unique learners. The completion rate is a rate so far, because some registrations are still in progress. Several periods are partial. Group differences were not tested for significance. The data ends on 8 April 2026.

## Tools

PostgreSQL, pgAdmin, Looker Studio.
