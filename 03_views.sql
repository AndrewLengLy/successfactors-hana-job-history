-- Reporting layer on top of EMP_JOB.
-- Each view answers a question HR or a manager asks about job history.

-- 1. Who holds which job today? ------------------------------------------------
-- The latest record on or before today, taking the highest SEQ_NUMBER when a
-- date holds more than one change.

CREATE VIEW V_EMP_JOB_CURRENT AS
SELECT
    e.USER_ID,
    e.FIRST_NAME || ' ' || e.LAST_NAME      AS EMPLOYEE_NAME,
    t.START_DATE                            AS EFFECTIVE_DATE,
    t.EVENT,
    t.EVENT_REASON,
    t.EMPL_STATUS,
    t.POSITION,
    t.POSITION_ENTRY_DATE,
    t.JOB_TITLE,
    t.JOB_CODE,
    jc.JOB_NAME                             AS JOB_CLASSIFICATION,
    t.PAY_GRADE,
    t.DEPARTMENT,
    d.DEPARTMENT_NAME,
    t.COST_CENTER,
    cc.COST_CENTER_NAME,
    t.MANAGER_ID,
    m.FIRST_NAME || ' ' || m.LAST_NAME      AS MANAGER_NAME,
    t.FTE,
    t.STANDARD_HOURS
FROM (
    SELECT j.*,
           ROW_NUMBER() OVER (PARTITION BY j.USER_ID
                              ORDER BY j.START_DATE DESC, j.SEQ_NUMBER DESC) AS RN
    FROM EMP_JOB j
    WHERE j.START_DATE <= CURRENT_DATE
) t
JOIN EMPLOYEE e                    ON e.USER_ID = t.USER_ID
LEFT JOIN EMPLOYEE m               ON m.USER_ID = t.MANAGER_ID
LEFT JOIN FO_DEPARTMENT d          ON d.DEPARTMENT_CODE = t.DEPARTMENT
LEFT JOIN FO_COST_CENTER cc        ON cc.COST_CENTER_CODE = t.COST_CENTER
LEFT JOIN FO_JOB_CLASSIFICATION jc ON jc.JOB_CODE = t.JOB_CODE
WHERE t.RN = 1;

-- 2. Who held which job on a given date? ---------------------------------------
-- Same logic as the "As of" date picker on the People Profile.
-- Example: SELECT * FROM TF_EMP_JOB_AS_OF('2024-06-30');

CREATE FUNCTION TF_EMP_JOB_AS_OF (IN p_as_of DATE)
RETURNS TABLE (
    USER_ID        NVARCHAR(20),
    EMPLOYEE_NAME  NVARCHAR(101),
    EFFECTIVE_DATE DATE,
    SEQ_NUMBER     INTEGER,
    EMPL_STATUS    NVARCHAR(2),
    JOB_TITLE      NVARCHAR(100),
    PAY_GRADE      NVARCHAR(10),
    DEPARTMENT     NVARCHAR(20),
    COST_CENTER    NVARCHAR(20),
    MANAGER_ID     NVARCHAR(20),
    FTE            DECIMAL(4,2)
)
LANGUAGE SQLSCRIPT SQL SECURITY INVOKER AS
BEGIN
    RETURN
    SELECT t.USER_ID,
           e.FIRST_NAME || ' ' || e.LAST_NAME AS EMPLOYEE_NAME,
           t.START_DATE AS EFFECTIVE_DATE,
           t.SEQ_NUMBER,
           t.EMPL_STATUS,
           t.JOB_TITLE,
           t.PAY_GRADE,
           t.DEPARTMENT,
           t.COST_CENTER,
           t.MANAGER_ID,
           t.FTE
    FROM (
        SELECT j.*,
               ROW_NUMBER() OVER (PARTITION BY j.USER_ID
                                  ORDER BY j.START_DATE DESC, j.SEQ_NUMBER DESC) AS RN
        FROM EMP_JOB j
        WHERE j.START_DATE <= :p_as_of
    ) t
    JOIN EMPLOYEE e ON e.USER_ID = t.USER_ID
    WHERE t.RN = 1;
END;

-- 3. What changed in each record? ----------------------------------------------
-- Rebuilds the "Show Changes Only" history panel: each record lists the fields
-- that differ from the record before it.

CREATE VIEW V_EMP_JOB_HISTORY AS
SELECT
    h.USER_ID,
    h.EMPLOYEE_NAME,
    h.START_DATE,
    h.SEQ_NUMBER,
    CASE WHEN h.SAME_DAY_COUNT > 1
         THEN '(' || CAST(h.SEQ_NUMBER AS NVARCHAR(5)) || ' of '
                  || CAST(h.SAME_DAY_COUNT AS NVARCHAR(5)) || ')'
         ELSE '' END                                    AS RECORD_LABEL,
    h.EVENT,
    h.EVENT_REASON,
    CASE WHEN h.RN = 1 THEN 'First record'
         ELSE RTRIM(
              CASE WHEN h.POSITION = h.P_POSITION OR (h.POSITION IS NULL AND h.P_POSITION IS NULL) THEN '' ELSE 'Position, ' END
           || CASE WHEN h.POSITION_ENTRY_DATE = h.P_POSITION_ENTRY_DATE OR (h.POSITION_ENTRY_DATE IS NULL AND h.P_POSITION_ENTRY_DATE IS NULL) THEN '' ELSE 'Position Entry Date, ' END
           || CASE WHEN h.JOB_CODE = h.P_JOB_CODE OR (h.JOB_CODE IS NULL AND h.P_JOB_CODE IS NULL) THEN '' ELSE 'Job Classification, ' END
           || CASE WHEN h.PAY_GRADE = h.P_PAY_GRADE OR (h.PAY_GRADE IS NULL AND h.P_PAY_GRADE IS NULL) THEN '' ELSE 'Pay Grade, ' END
           || CASE WHEN h.DEPARTMENT = h.P_DEPARTMENT OR (h.DEPARTMENT IS NULL AND h.P_DEPARTMENT IS NULL) THEN '' ELSE 'Department, ' END
           || CASE WHEN h.COST_CENTER = h.P_COST_CENTER OR (h.COST_CENTER IS NULL AND h.P_COST_CENTER IS NULL) THEN '' ELSE 'Cost Center, ' END
           || CASE WHEN h.MANAGER_ID = h.P_MANAGER_ID OR (h.MANAGER_ID IS NULL AND h.P_MANAGER_ID IS NULL) THEN '' ELSE 'Supervisor, ' END
           || CASE WHEN h.EMPL_STATUS = h.P_EMPL_STATUS OR (h.EMPL_STATUS IS NULL AND h.P_EMPL_STATUS IS NULL) THEN '' ELSE 'Employee Status, ' END
           || CASE WHEN h.FTE = h.P_FTE OR (h.FTE IS NULL AND h.P_FTE IS NULL) THEN '' ELSE 'FTE, ' END
           || CASE WHEN h.COUNTRY = h.P_COUNTRY OR (h.COUNTRY IS NULL AND h.P_COUNTRY IS NULL) THEN '' ELSE 'Country, ' END
           || CASE WHEN h.WORK_SCHEDULE = h.P_WORK_SCHEDULE OR (h.WORK_SCHEDULE IS NULL AND h.P_WORK_SCHEDULE IS NULL) THEN '' ELSE 'Work Schedule, ' END
           , ', ')
    END                                                 AS CHANGED_FIELDS,
    h.CREATED_BY,
    h.LAST_MODIFIED_SOURCE
FROM (
    SELECT j.*,
           e.FIRST_NAME || ' ' || e.LAST_NAME AS EMPLOYEE_NAME,
           ROW_NUMBER() OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS RN,
           COUNT(*)     OVER (PARTITION BY j.USER_ID, j.START_DATE)                        AS SAME_DAY_COUNT,
           LAG(j.POSITION)            OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_POSITION,
           LAG(j.POSITION_ENTRY_DATE) OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_POSITION_ENTRY_DATE,
           LAG(j.JOB_CODE)            OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_JOB_CODE,
           LAG(j.PAY_GRADE)           OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_PAY_GRADE,
           LAG(j.DEPARTMENT)          OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_DEPARTMENT,
           LAG(j.COST_CENTER)         OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_COST_CENTER,
           LAG(j.MANAGER_ID)          OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_MANAGER_ID,
           LAG(j.EMPL_STATUS)         OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_EMPL_STATUS,
           LAG(j.FTE)                 OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_FTE,
           LAG(j.COUNTRY)             OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_COUNTRY,
           LAG(j.WORK_SCHEDULE)       OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS P_WORK_SCHEDULE
    FROM EMP_JOB j
    JOIN EMPLOYEE e ON e.USER_ID = j.USER_ID
) h;

-- 4. How long has each person been in their position? --------------------------
-- Matches the "Time In Position" field on Job Information.

CREATE VIEW V_TIME_IN_POSITION AS
SELECT
    c.USER_ID,
    c.EMPLOYEE_NAME,
    c.JOB_TITLE,
    c.POSITION_ENTRY_DATE,
    DAYS_BETWEEN(c.POSITION_ENTRY_DATE, CURRENT_DATE)                     AS DAYS_IN_POSITION,
    ROUND(DAYS_BETWEEN(c.POSITION_ENTRY_DATE, CURRENT_DATE) / 365.25, 1)  AS YEARS_IN_POSITION
FROM V_EMP_JOB_CURRENT c;

-- 5. Pay grade movement from hire to today -------------------------------------

CREATE VIEW V_PAY_GRADE_PROGRESSION AS
SELECT
    c.USER_ID,
    c.EMPLOYEE_NAME,
    f.PAY_GRADE                       AS HIRE_PAY_GRADE,
    c.PAY_GRADE                       AS CURRENT_PAY_GRADE,
    gc.GRADE_LEVEL - gf.GRADE_LEVEL   AS GRADE_LEVELS_GAINED,
    p.PROMOTIONS
FROM V_EMP_JOB_CURRENT c
JOIN (
    SELECT j.USER_ID, j.PAY_GRADE,
           ROW_NUMBER() OVER (PARTITION BY j.USER_ID ORDER BY j.START_DATE, j.SEQ_NUMBER) AS RN
    FROM EMP_JOB j
) f ON f.USER_ID = c.USER_ID AND f.RN = 1
JOIN FO_PAY_GRADE gf ON gf.PAY_GRADE = f.PAY_GRADE
JOIN FO_PAY_GRADE gc ON gc.PAY_GRADE = c.PAY_GRADE
JOIN (
    SELECT USER_ID, SUM(CASE WHEN EVENT = 'PROMOTION' THEN 1 ELSE 0 END) AS PROMOTIONS
    FROM EMP_JOB
    GROUP BY USER_ID
) p ON p.USER_ID = c.USER_ID;

-- 6. Job events by year ---------------------------------------------------------

CREATE VIEW V_EVENT_SUMMARY AS
SELECT
    YEAR(j.START_DATE)   AS EVENT_YEAR,
    j.EVENT,
    r.EVENT_REASON_NAME,
    COUNT(*)             AS RECORDS
FROM EMP_JOB j
JOIN FO_EVENT_REASON r ON r.EVENT_REASON = j.EVENT_REASON
GROUP BY YEAR(j.START_DATE), j.EVENT, r.EVENT_REASON_NAME;
