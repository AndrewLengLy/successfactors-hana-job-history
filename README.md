# SuccessFactors Job History Model on SAP HANA Cloud

A SQL data model that rebuilds Employee Central's effective-dated Job Information (the EmpJob entity) on SAP HANA Cloud, with reporting views and data quality checks.

Andrew Leng Ly, December 2026

## What it does

| File | Contents |
| --- | --- |
| `01_schema.sql` | Column tables for foundation objects, employees, effective-dated job records and the approval trail |
| `02_seed.sql` | 23 job records for 12 employees, plus approval steps |
| `03_views.sql` | Current job, job as of any date, change history, time in position, pay grade progression, events by year |
| `04_checks.sql` | Six data quality checks that should return no rows |
| `05_headcount.sql` | A month calendar and views for month-end headcount and FTE, hires, separations, transfers, promotions, turnover by year and span of control |

The model follows how Employee Central stores job data. Each change is a new row with a start date. Two changes on one date are separated by a sequence number. A record ends the day before the next one starts.

## Where the data comes from

Molly Huddleston's three Job Information records, her org codes, pay grade, cost center and the approval trail on her Jan 1, 2025 record were captured from a SuccessFactors demo instance (BestRun sample company) on 8 Dec 2026. Her team members' names come from the same instance. Their job histories are sample data written to cover a promotion, a transfer, a leave of absence and an FTE change. Geoff Hill and Gregory Owens hold the demo's position codes 3000979 and 3000978. Priya Nair and Luis Ortega are invented employees who resigned, so the turnover views have separations to count.

The `V_EMP_JOB_HISTORY` view reproduces the demo's history panel for Molly:

| Date | Record | Changed fields |
| --- | --- | --- |
| 2017-01-01 | (1 of 2) | First record |
| 2017-01-01 | (2 of 2) | Supervisor |
| 2025-01-01 | | Position Entry Date, Country, Work Schedule |

The demo also lists Default Overtime Compensation Variant on the second 2017 record. That field is left out of this model.

SuccessFactors history panel in the demo instance:

![SuccessFactors Job Information history panel](docs/successfactors-history-panel.jpg)

The same history rebuilt by `V_EMP_JOB_HISTORY`, from a local test run:

![Change history view output](docs/change-history-view.png)

## Headcount and turnover

`05_headcount.sql` adds month-end reporting on the same job records. Each employee's latest record on or before a month end decides whether they count, so a leave of absence or a separation drops them from headcount in the right month.

| View | Answers |
| --- | --- |
| `V_HEADCOUNT_MONTHLY` | Headcount, FTE and people on unpaid leave at each month end, by department |
| `V_MOVEMENTS_MONTHLY` | Hires, separations, promotions, and transfers in and out, by month and department |
| `V_TURNOVER_ANNUAL` | Separations divided by the average of the twelve month-end headcounts |
| `V_SPAN_OF_CONTROL` | Active direct reports and their FTE for each manager today |

From the local test run: Molly Huddleston has 8 direct reports at 7.8 FTE, which matches the 8 positions under her in the demo's position org chart. Turnover is 9.2% in 2023 and 9.5% in 2025, one separation each year.

![Headcount and turnover view output](docs/headcount-turnover-views.png)

## Run it on SAP HANA Cloud

1. Sign up for an SAP BTP trial account and add the SAP HANA Cloud free tier service.
2. Open SAP HANA Cloud Central and create an SAP HANA database instance on the free tier plan. Save the DBADMIN password.
3. Start the instance. Free tier instances stop every night, so restart it each day before you work.
4. Open SAP HANA Database Explorer from the instance and open a SQL console.
5. Create a schema and switch to it:
   ```sql
   CREATE SCHEMA SF_JOB_HISTORY;
   SET SCHEMA SF_JOB_HISTORY;
   ```
6. Run the files in order: `01_schema.sql`, `02_seed.sql`, `03_views.sql`, then `05_headcount.sql`.
7. Try the reports:
   ```sql
   SELECT * FROM V_EMP_JOB_CURRENT;
   SELECT * FROM TF_EMP_JOB_AS_OF('2024-06-30');
   SELECT * FROM V_EMP_JOB_HISTORY WHERE CHANGED_FIELDS <> 'First record';
   SELECT * FROM V_PAY_GRADE_PROGRESSION;
   SELECT * FROM V_TURNOVER_ANNUAL;
   SELECT * FROM V_HEADCOUNT_MONTHLY WHERE MONTH_END = '2026-11-30';
   ```
8. Run `04_checks.sql` one query at a time.

An instance that is not restarted for 30 days is deleted. The scripts rebuild everything in under a minute.

## Expected check results

Two checks return rows on purpose:

- **Check 4** lists Jerry Choate, Head of R&D. He is the top of this org, so no supervisor is expected.
- **Check 5** flags William Anthony Skinner's Jan 1, 2026 FTE change. It came through Manager Self-Service with no approval on record, which is the kind of gap an audit would ask about.

## Testing

The schema, seed data, views and checks were run end to end in DuckDB, with HANA functions (`ADD_DAYS`, `DAYS_BETWEEN`) mapped to equivalents. All views returned the expected rows. The HANA-only parts, the `CREATE COLUMN TABLE` statements, the SQLScript table function and the `SERIES_GENERATE_DATE` call that fills the month calendar, follow HANA syntax but were not run on a live HANA instance. The local run filled the calendar with DuckDB's `generate_series`. Run step 6 first and fix any syntax message before moving on.

## Next steps

- Build a calculation view in SAP Business Application Studio on top of `V_HEADCOUNT_MONTHLY` and `V_MOVEMENTS_MONTHLY`.
- Replace the seed data with an extract from the Employee Central OData API (`EmpJob` entity) using an Integration Center export.
