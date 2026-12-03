-- 02_clean_views.sql
-- Fix the problems found in 01 without touching the raw tables.
-- Dashboards and analysis read only from these clean views.

DROP VIEW IF EXISTS v_jobs_clean;
CREATE VIEW v_jobs_clean AS
SELECT
    j.job_id,
    j.employer_id,
    e.industry,
    e.company_size,
    j.title,
    -- standardize category labels: trim spaces, map upper-case variants back
    CASE UPPER(TRIM(j.category))
        WHEN 'DATA & ANALYTICS'     THEN 'Data & Analytics'
        WHEN 'SOFTWARE ENGINEERING' THEN 'Software Engineering'
        WHEN 'SALES'                THEN 'Sales'
        WHEN 'CUSTOMER SUPPORT'     THEN 'Customer Support'
        WHEN 'HEALTHCARE'           THEN 'Healthcare'
        WHEN 'FINANCE & ACCOUNTING' THEN 'Finance & Accounting'
        WHEN 'OPERATIONS'           THEN 'Operations'
        WHEN 'MARKETING'            THEN 'Marketing'
    END AS category,
    j.country,
    j.is_remote,
    j.is_sponsored,
    -- fix inverted salary ranges
    MIN(j.salary_min_usd, j.salary_max_usd) AS salary_min_usd,
    MAX(j.salary_min_usd, j.salary_max_usd) AS salary_max_usd,
    j.posted_date,
    j.closed_date,
    CASE WHEN e.employer_id IS NULL THEN 1 ELSE 0 END AS employer_missing
FROM jobs j
LEFT JOIN employers e ON e.employer_id = j.employer_id;

DROP VIEW IF EXISTS v_applications_clean;
CREATE VIEW v_applications_clean AS
WITH ranked AS (
    SELECT a.*,
           ROW_NUMBER() OVER (
               PARTITION BY job_id, seeker_id, applied_date
               ORDER BY application_id
           ) AS rn
    FROM applications a
)
SELECT
    application_id,
    job_id,
    seeker_id,
    applied_date,
    status,
    -- a hire date before the application date is impossible: set it to NULL
    CASE WHEN hired_date < applied_date THEN NULL ELSE hired_date END AS hired_date,
    CASE WHEN hired_date < applied_date THEN 1 ELSE 0 END AS hired_date_invalid,
    -- furthest stage reached (rejected = stopped at some stage)
    CASE status
        WHEN 'hired'     THEN 4
        WHEN 'offer'     THEN 3
        WHEN 'interview' THEN 2
        WHEN 'reviewed'  THEN 1
        ELSE 0
    END AS stage_reached
FROM ranked
WHERE rn = 1;   -- keep only the first copy of each duplicate
