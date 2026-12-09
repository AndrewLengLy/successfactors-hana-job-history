# SuccessFactors Job History Model on SAP HANA Cloud

A SQL data model that rebuilds Employee Central's effective-dated Job Information (the EmpJob entity) on SAP HANA Cloud, with reporting views and data quality checks.

Andrew Leng Ly, December 2026

## What it does

| File | Contents |
| --- | --- |
| `01_schema.sql` | Column tables for foundation objects, employees, effective-dated job records and the approval trail |
| `02_seed.sql` | 17 job records for 8 employees, plus approval steps |
| `03_views.sql` | Current job, job as of any date, change history, time in position, pay grade progression, events by year |
| `04_checks.sql` | Six data quality checks that should return no rows |

The model follows how Employee Central stores job data. Each change is a new row with a start date. Two changes on one date are separated by a sequence number. A record ends the day before the next one starts.

## Where the data comes from

Molly Huddleston's three Job Information records, her org codes, pay grade, cost center and the approval trail on her Jan 1, 2025 record were captured from a SuccessFactors demo instance (BestRun sample company) on 8 Dec 2026. Her team members' names come from the same instance. Their job histories are sample data written to cover a promotion, a transfer, a leave of absence and an FTE change.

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
6. Run the files in order: `01_schema.sql`, `02_seed.sql`, `03_views.sql`.
7. Try the reports:
   ```sql
   SELECT * FROM V_EMP_JOB_CURRENT;
   SELECT * FROM TF_EMP_JOB_AS_OF('2024-06-30');
   SELECT * FROM V_EMP_JOB_HISTORY WHERE CHANGED_FIELDS <> 'First record';
   SELECT * FROM V_PAY_GRADE_PROGRESSION;
   ```
8. Run `04_checks.sql` one query at a time.

An instance that is not restarted for 30 days is deleted. The scripts rebuild everything in under a minute.

## Expected check results

Two checks return rows on purpose:

- **Check 4** lists Jerry Choate, Head of R&D. He is the top of this org, so no supervisor is expected.
- **Check 5** flags William Anthony Skinner's Jan 1, 2026 FTE change. It came through Manager Self-Service with no approval on record, which is the kind of gap an audit would ask about.

## Testing

The schema, seed data, views and checks were run end to end in DuckDB, with HANA functions (`ADD_DAYS`, `DAYS_BETWEEN`) mapped to equivalents. All views returned the expected rows. The HANA-only parts, the `CREATE COLUMN TABLE` statements and the SQLScript table function, follow HANA syntax but were not run on a live HANA instance. Run step 6 first and fix any syntax message before moving on.

## Next steps

- Build a calculation view on `EMP_JOB` in SAP Business Application Studio for headcount by department and month.
- Replace the seed data with an extract from the Employee Central OData API (`EmpJob` entity) using an Integration Center export.
