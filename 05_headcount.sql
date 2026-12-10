-- Headcount and movement reporting on EMP_JOB.
-- Month-end snapshots, hires, separations, transfers and turnover by department.
-- These are SQL views; a calculation view in SAP Business Application Studio can sit on top of them.

-- Month calendar ----------------------------------------------------------------

CREATE COLUMN TABLE DIM_MONTH (
    MONTH_START  DATE PRIMARY KEY,
    MONTH_END    DATE NOT NULL
);

-- Jan 2017 to Dec 2026, one row per month. SERIES_GENERATE_DATE returns the start
-- of each period and the start of the next, so the month end is one day earlier.
INSERT INTO DIM_MONTH
SELECT GENERATED_PERIOD_START, ADD_DAYS(GENERATED_PERIOD_END, -1)
FROM SERIES_GENERATE_DATE('INTERVAL 1 MONTH', '2017-01-01', '2027-01-01');

-- 1. Headcount and FTE at each month end, by department -------------------------
-- Takes each employee's latest record on or before the month end. Active employees
-- count toward headcount and FTE; unpaid leave is counted on its own; terminated
-- employees drop out.

CREATE VIEW V_HEADCOUNT_MONTHLY AS
SELECT
    x.MONTH_END,
    x.DEPARTMENT,
    d.DEPARTMENT_NAME,
    SUM(CASE WHEN x.EMPL_STATUS = 'A' THEN 1 ELSE 0 END)     AS HEADCOUNT,
    SUM(CASE WHEN x.EMPL_STATUS = 'A' THEN x.FTE ELSE 0 END) AS FTE,
    SUM(CASE WHEN x.EMPL_STATUS = 'U' THEN 1 ELSE 0 END)     AS ON_LEAVE
FROM (
    SELECT m.MONTH_END, j.USER_ID, j.DEPARTMENT, j.EMPL_STATUS, j.FTE,
           ROW_NUMBER() OVER (PARTITION BY m.MONTH_END, j.USER_ID
                              ORDER BY j.START_DATE DESC, j.SEQ_NUMBER DESC) AS RN
    FROM DIM_MONTH m
    JOIN EMP_JOB j ON j.START_DATE <= m.MONTH_END
) x
LEFT JOIN FO_DEPARTMENT d ON d.DEPARTMENT_CODE = x.DEPARTMENT
WHERE x.RN = 1
  AND x.EMPL_STATUS IN ('A', 'U')
GROUP BY x.MONTH_END, x.DEPARTMENT, d.DEPARTMENT_NAME;

-- 2. Movements in each month, by department -------------------------------------
-- A transfer counts in for the new department and out for the old one.

CREATE VIEW V_MOVEMENTS_MONTHLY AS
SELECT
    m.MONTH_END,
    v.DEPARTMENT,
    SUM(v.HIRE)         AS HIRES,
    SUM(v.SEPARATION)   AS SEPARATIONS,
    SUM(v.PROMOTION)    AS PROMOTIONS,
    SUM(v.TRANSFER_IN)  AS TRANSFERS_IN,
    SUM(v.TRANSFER_OUT) AS TRANSFERS_OUT
FROM (
    SELECT e.START_DATE, e.DEPARTMENT,
           CASE WHEN e.EVENT = 'HIRE' THEN 1 ELSE 0 END        AS HIRE,
           CASE WHEN e.EVENT = 'TERMINATION' THEN 1 ELSE 0 END AS SEPARATION,
           CASE WHEN e.EVENT = 'PROMOTION' THEN 1 ELSE 0 END   AS PROMOTION,
           CASE WHEN e.PREV_DEPARTMENT IS NOT NULL
                 AND e.DEPARTMENT <> e.PREV_DEPARTMENT THEN 1 ELSE 0 END AS TRANSFER_IN,
           0 AS TRANSFER_OUT
    FROM (
        SELECT j.*, LAG(j.DEPARTMENT) OVER (PARTITION BY j.USER_ID
                                            ORDER BY j.START_DATE, j.SEQ_NUMBER) AS PREV_DEPARTMENT
        FROM EMP_JOB j
    ) e
    UNION ALL
    SELECT e.START_DATE, e.PREV_DEPARTMENT, 0, 0, 0, 0, 1
    FROM (
        SELECT j.*, LAG(j.DEPARTMENT) OVER (PARTITION BY j.USER_ID
                                            ORDER BY j.START_DATE, j.SEQ_NUMBER) AS PREV_DEPARTMENT
        FROM EMP_JOB j
    ) e
    WHERE e.PREV_DEPARTMENT IS NOT NULL
      AND e.DEPARTMENT <> e.PREV_DEPARTMENT
) v
JOIN DIM_MONTH m ON v.START_DATE BETWEEN m.MONTH_START AND m.MONTH_END
GROUP BY m.MONTH_END, v.DEPARTMENT
HAVING SUM(v.HIRE) + SUM(v.SEPARATION) + SUM(v.PROMOTION)
     + SUM(v.TRANSFER_IN) + SUM(v.TRANSFER_OUT) > 0;

-- 3. Turnover by calendar year ----------------------------------------------------
-- Separations divided by the average of the twelve month-end headcounts.

CREATE VIEW V_TURNOVER_ANNUAL AS
SELECT
    h.CALENDAR_YEAR,
    h.AVG_HEADCOUNT,
    COALESCE(s.SEPARATIONS, 0)                                       AS SEPARATIONS,
    ROUND(COALESCE(s.SEPARATIONS, 0) * 100.0 / h.AVG_HEADCOUNT, 1)   AS TURNOVER_PCT
FROM (
    SELECT YEAR(MONTH_END) AS CALENDAR_YEAR, ROUND(AVG(TOTAL), 2) AS AVG_HEADCOUNT
    FROM (
        SELECT MONTH_END, SUM(HEADCOUNT) AS TOTAL
        FROM V_HEADCOUNT_MONTHLY
        GROUP BY MONTH_END
    ) t
    GROUP BY YEAR(MONTH_END)
) h
LEFT JOIN (
    SELECT YEAR(START_DATE) AS CALENDAR_YEAR, COUNT(*) AS SEPARATIONS
    FROM EMP_JOB
    WHERE EVENT = 'TERMINATION'
    GROUP BY YEAR(START_DATE)
) s ON s.CALENDAR_YEAR = h.CALENDAR_YEAR;

-- 4. Span of control today ----------------------------------------------------------
-- Active direct reports per manager, from the current job view.

CREATE VIEW V_SPAN_OF_CONTROL AS
SELECT
    c.MANAGER_ID,
    c.MANAGER_NAME,
    COUNT(*)    AS DIRECT_REPORTS,
    SUM(c.FTE)  AS DIRECT_REPORT_FTE
FROM V_EMP_JOB_CURRENT c
WHERE c.EMPL_STATUS = 'A'
  AND c.MANAGER_ID IS NOT NULL
GROUP BY c.MANAGER_ID, c.MANAGER_NAME;
