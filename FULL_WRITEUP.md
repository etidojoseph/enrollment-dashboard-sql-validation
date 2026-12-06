# Full Write-up: Enrollment Dashboard and SQL Validation

Excelerate Data Visualization Associate virtual internship, Team 2, Week 3.

**Dashboard (view only):** https://datastudio.google.com/reporting/6a22ac6f-237f-4713-9fa5-068ab2b55f66

## 1. Summary

The goal was to turn cleaned enrollment data into an interactive dashboard that shows who completes the programs, and to prove every number on it with SQL. The dashboard has five pages and reads 36,998 registrations from 21,799 learners across 40 programs. Every dashboard value was matched to a PostgreSQL query, and all of them matched.

The main result: program completion is 40.3% and looks similar across most groups, but 55% of registrations have no recorded outcome, which limits what the rate can say.

## 2. Data

The dashboard reads one integrated view, `clean.integrated_enrollments`, built from three cleaned tables (registrations, learner demographics, program details).

- 36,998 rows, one per registration (36,998 distinct registration keys)
- 23 columns
- 21,799 unique learners, 40 program names
- Data ends on 8 April 2026, which is used as the reference date for "last 7 days" and "last 6 months"

A join check confirmed that the view has exactly one row per registration, so no registration is counted twice.

## 3. Dashboard design

The dashboard moves from the overall picture to the detail.

| Page | Question it answers |
|---|---|
| 1 Overview | How are we doing overall? |
| 2 Program Performance | Which programs and program types differ? |
| 3 Learner Demographics | Who takes part, and do outcomes differ? |
| 4 Fields of Study and Faculty | Do fields of study and faculties differ? |
| 5 Trends and Lead Time | How does activity change, and how long between sign-up and application? |

Every page has six filters (date range, program, host country, funding category, age band, application status). Pages 3, 4 and 5 add field of study and degree level drop-downs.

Design choices of my own:
- Column charts, not lines, for trends. A line joins a partial month to full months and makes the end of the series look like a fall.
- "No outcome recorded" is shown as its own bar, so it is not read as dropouts.
- Missing values get plain labels ("Missing", "No valid age") instead of blanks.
- One colour family, values printed on bars, axes starting at zero.
- A fifth page for trends and lead time; a separate country and funding page was left out because funding mix is almost identical (about 40/40/20) in all ten host countries.

## 4. KPI definitions

| KPI | Definition | Value |
|---|---|---|
| Total Registrations | Distinct registrations | 36,998 |
| Unique Learners | Distinct learners | 21,799 |
| Recorded Outcomes | Completed + In Progress + Dropped Out | 16,651 |
| Program Completion Rate | Completed / Recorded Outcomes | 40.3% (6,717 / 16,651) |
| Median Lead Time | Median days from sign-up to application, valid values only | 7 days |

Assumptions:
- "N/A" means no outcome was recorded. It is left out of the rate and is not treated as a dropout.
- In Progress counts as not completed yet, so the rate is a rate so far.
- Lead times below zero (3,119 values, all exactly -2 days) are excluded as invalid.

## 5. SQL validation

Each dashboard number was compared with the result of a query run on the same view.

Techniques used:
- Conditional aggregation (`COUNT ... FILTER`) for recorded outcomes and completion rates
- CTEs and `generate_series` for daily, monthly and quarterly series that keep days with no sign-ups
- `LAG` window function for change between periods
- `PERCENTILE_CONT` for the median lead time
- `ROLLUP` for totals rows
- A three-table join check for duplicate rows

Examples of values that matched:

| Dashboard value | SQL result |
|---|---|
| Total registrations | 36,998 |
| Completion rate | 40.3% |
| Daily sign-ups, 2 to 8 April 2026 | 38, 23, 43, 38, 37, 35, 34 (248) |
| Monthly sign-ups, 9 Oct 2025 to 8 Apr 2026 | 7,095 in total |
| Lead time bands | 3,030; 15,330; 6,116; 6,352; 3,051 (33,879) |

The queries are in `sql/week3_dashboard_validation/`, and the result screenshots are in `screenshots/sql_results/`.

### Refresh test

To check that the dashboard reads live data, I added one clearly marked test registration to the hosted table and refreshed the report. Total registrations went from 36,998 to 36,999 and unique learners from 21,799 to 21,800. After deleting the row and refreshing again, both returned to their original values. Screenshots are in `screenshots/refresh_test/`.

## 6. Findings

Each finding is what the data shows, a possible reading, and a limit.

1. **Completion is about 40% in most groups.** Programs range from 34.7% (Software Engineering Study Abroad) to 44.7%. Faculties range from 38.3% to 42.1%, degree levels from 38.2% to 41.6%, and program lengths from 38.9% to 41.9%. Each program rate rests on 375 to 488 outcomes, so some of the spread may be chance. No significance tests were run.
2. **55% of registrations have no outcome.** Outcomes exist only for Accepted (8,341) and Enrolled (8,310) registrations. Another 4,073 registrations with the application status Completed have no outcome, which looks like a recording gap.
3. **Sign-ups are steady.** Full quarters range from 3,493 to 3,627 sign-ups, with changes of -3.7% to +2.9%. The last seven days average 35.4 a day, against 38.8 to 39.8 a day in each full month since November 2025.
4. **Lead time has two odd patterns.** All 3,119 negative values are exactly -2 days, and 3,051 values are exactly 90 days, with none between 31 and 89. These look like entry rules or placeholders, though this is a hypothesis.
5. **Funding mix is the same everywhere.** About 40% fully funded, 40% partial scholarship and 20% self-funded in all ten host countries, with similar completion rates.

## 7. Recommendations

1. **Close the outcome recording gap.** Gap: 4,073 Completed applications have no outcome, and 55% of all registrations have none. Action: agree that every Completed application carries a completion status and add a regular check for mismatches. Measure: registrations with the status Completed and no outcome (4,073 now, target zero).
2. **Watch the recent drop in daily sign-ups.** Gap: 35.4 a day against 38.8 to 39.8. Action: confirm the latest days are fully loaded, then review weekly. Measure: average sign-ups a day per week.
3. **Record drop-out reasons and outcome dates.** Gap: 3,189 dropped out and 6,745 are still in progress, with no reason or date. Action: add both fields and review the lowest-rate programs once the gaps have been tested. Measure: share of drop-outs with a reason.

## 8. Limitations

- Counts are registrations, not unique learners.
- The completion rate is a rate so far.
- Q3 2023, October 2025, April 2026 and Q2 2026 are partial periods and are labelled as such.
- Group differences were not tested for significance, and no causes are claimed.
- Funding is a category only, with no amounts.
- The data is a fixed snapshot ending on 8 April 2026.

## 9. What I learned

- A join can quietly duplicate rows, so check the row count before drawing anything.
- Every number on a dashboard needs a source query.
- Showing missing data honestly changes the story: 55% with no outcome matters more than a 40% rate.
- A recommendation is stronger when it names the gap, the action and how to measure it.

## 10. Repository contents

- `README.md`: short overview
- `sql/`: Week 2 cleaning and validation queries; Week 3 queries Q1 to Q12
- `screenshots/`: dashboard pages, SQL results, refresh test
