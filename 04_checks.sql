-- Data quality checks to run before go-live and after every data load.
-- Each query should return no rows. Any row returned is a record to fix or explain.

-- Check 1: END_DATE does not line up with the next record.
-- Rule: a record ends the day before the next one starts. When two records share
-- a start date, the earlier sequence ends on that same date. The last record ends 9999-12-31.
SELECT USER_ID, START_DATE, SEQ_NUMBER, END_DATE, EXPECTED_END_DATE
FROM (
    SELECT j.USER_ID, j.START_DATE, j.SEQ_NUMBER, j.END_DATE,
           CASE
               WHEN LEAD(j.START_DATE) OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) IS NULL
                   THEN CAST('9999-12-31' AS DATE)
               WHEN LEAD(j.START_DATE) OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) = j.START_DATE
                   THEN j.START_DATE
               ELSE ADD_DAYS(LEAD(j.START_DATE) OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER), -1)
           END AS EXPECTED_END_DATE
    FROM EMP_JOB j
) x
WHERE END_DATE <> EXPECTED_END_DATE;

-- Check 2: a record that ends before it starts.
SELECT USER_ID, START_DATE, SEQ_NUMBER, END_DATE
FROM EMP_JOB
WHERE END_DATE < START_DATE;

-- Check 3: supervisor points at someone who is not in EMPLOYEE.
SELECT j.USER_ID, j.START_DATE, j.SEQ_NUMBER, j.MANAGER_ID
FROM EMP_JOB j
LEFT JOIN EMPLOYEE m ON m.USER_ID = j.MANAGER_ID
WHERE j.MANAGER_ID IS NOT NULL
  AND m.USER_ID IS NULL;

-- Check 4: active employee with no supervisor today.
-- The head of the organization is expected here; anyone else needs a supervisor.
SELECT USER_ID, EMPLOYEE_NAME, JOB_TITLE
FROM V_EMP_JOB_CURRENT
WHERE EMPL_STATUS = 'A'
  AND MANAGER_ID IS NULL;

-- Check 5: change made in Manager Self-Service with no approval trail.
SELECT j.USER_ID, j.START_DATE, j.SEQ_NUMBER, j.EVENT_REASON, j.CREATED_BY
FROM EMP_JOB j
LEFT JOIN WF_APPROVAL a
       ON a.USER_ID = j.USER_ID
      AND a.START_DATE = j.START_DATE
      AND a.SEQ_NUMBER = j.SEQ_NUMBER
      AND a.ACTION = 'APPROVE'
WHERE j.LAST_MODIFIED_SOURCE = 'Manager Self-Service'
  AND a.USER_ID IS NULL;

-- Check 6: event reason not in the foundation table.
SELECT j.USER_ID, j.START_DATE, j.SEQ_NUMBER, j.EVENT_REASON
FROM EMP_JOB j
LEFT JOIN FO_EVENT_REASON r ON r.EVENT_REASON = j.EVENT_REASON
WHERE r.EVENT_REASON IS NULL;
