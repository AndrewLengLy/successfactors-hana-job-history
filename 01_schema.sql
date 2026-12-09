-- SAP HANA Cloud: SuccessFactors Employee Central job history model
-- Mirrors the effective-dated EmpJob entity (Job Information) and its approval trail.
-- Run in SAP HANA Database Explorer against a HANA Cloud trial or free tier instance.

-- Foundation objects ----------------------------------------------------------

CREATE COLUMN TABLE FO_DEPARTMENT (
    DEPARTMENT_CODE   NVARCHAR(20)  PRIMARY KEY,
    DEPARTMENT_NAME   NVARCHAR(100) NOT NULL,
    DIVISION_CODE     NVARCHAR(20)
);

CREATE COLUMN TABLE FO_COST_CENTER (
    COST_CENTER_CODE  NVARCHAR(20)  PRIMARY KEY,
    COST_CENTER_NAME  NVARCHAR(100) NOT NULL
);

CREATE COLUMN TABLE FO_JOB_CLASSIFICATION (
    JOB_CODE          NVARCHAR(20)  PRIMARY KEY,
    JOB_NAME          NVARCHAR(100) NOT NULL
);

CREATE COLUMN TABLE FO_PAY_GRADE (
    PAY_GRADE         NVARCHAR(10)  PRIMARY KEY,
    PAY_GRADE_NAME    NVARCHAR(50)  NOT NULL,
    GRADE_LEVEL       INTEGER       NOT NULL
);

CREATE COLUMN TABLE FO_EVENT_REASON (
    EVENT_REASON      NVARCHAR(20)  PRIMARY KEY,
    EVENT_REASON_NAME NVARCHAR(100) NOT NULL,
    EVENT             NVARCHAR(20)  NOT NULL
);

-- People ------------------------------------------------------------------------

CREATE COLUMN TABLE EMPLOYEE (
    USER_ID           NVARCHAR(20)  PRIMARY KEY,
    FIRST_NAME        NVARCHAR(50)  NOT NULL,
    LAST_NAME         NVARCHAR(50)  NOT NULL,
    HIRE_DATE         DATE          NOT NULL
);

-- Effective-dated job information (EmpJob) -------------------------------------
-- One row per change. Two changes on the same date are told apart by SEQ_NUMBER,
-- which is how the People Profile shows "Jan 1, 2017 (1 of 2)" and "(2 of 2)".

CREATE COLUMN TABLE EMP_JOB (
    USER_ID              NVARCHAR(20)  NOT NULL,
    START_DATE           DATE          NOT NULL,
    SEQ_NUMBER           INTEGER       NOT NULL,
    END_DATE             DATE          NOT NULL,
    EVENT                NVARCHAR(20)  NOT NULL,
    EVENT_REASON         NVARCHAR(20)  NOT NULL,
    EMPL_STATUS          NVARCHAR(2)   NOT NULL,   -- A active, U unpaid leave, T terminated
    POSITION             NVARCHAR(20),
    POSITION_ENTRY_DATE  DATE,
    COMPANY              NVARCHAR(20),
    BUSINESS_UNIT        NVARCHAR(20),
    DIVISION             NVARCHAR(20),
    DEPARTMENT           NVARCHAR(20),
    LOCATION             NVARCHAR(20),
    COST_CENTER          NVARCHAR(20),
    MANAGER_ID           NVARCHAR(20),
    JOB_CODE             NVARCHAR(20),
    JOB_TITLE            NVARCHAR(100),
    PAY_GRADE            NVARCHAR(10),
    REGULAR_TEMP         NVARCHAR(1),
    STANDARD_HOURS       DECIMAL(5,2),
    FTE                  DECIMAL(4,2),
    COUNTRY              NVARCHAR(3),
    WORK_SCHEDULE        NVARCHAR(20),
    CREATED_BY           NVARCHAR(100),
    CREATED_ON           TIMESTAMP,
    LAST_MODIFIED_SOURCE NVARCHAR(50),
    PRIMARY KEY (USER_ID, START_DATE, SEQ_NUMBER)
);

-- Approval trail for each job record (Approval History panel) -------------------

CREATE COLUMN TABLE WF_APPROVAL (
    USER_ID        NVARCHAR(20)  NOT NULL,
    START_DATE     DATE          NOT NULL,
    SEQ_NUMBER     INTEGER       NOT NULL,
    STEP           INTEGER       NOT NULL,
    ACTION         NVARCHAR(20)  NOT NULL,   -- INITIATE, APPROVE, SENDBACK
    ACTOR          NVARCHAR(100) NOT NULL,
    ON_BEHALF_OF   NVARCHAR(100),
    ACTION_TS      TIMESTAMP     NOT NULL,
    PRIMARY KEY (USER_ID, START_DATE, SEQ_NUMBER, STEP)
);
