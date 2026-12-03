-- 02_clean_views.sql  (SQL Server)
-- Fix the problems found in 01 without touching the raw tables.
USE TalentHub;
GO

CREATE OR ALTER VIEW v_jobs_clean AS
SELECT
    j.job_id,
    j.employer_id,
    e.industry,
    e.company_size,
    j.title,
    CASE UPPER(LTRIM(RTRIM(j.category)))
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
    CASE WHEN j.salary_min_usd <= j.salary_max_usd THEN j.salary_min_usd ELSE j.salary_max_usd END AS salary_min_usd,
    CASE WHEN j.salary_min_usd <= j.salary_max_usd THEN j.salary_max_usd ELSE j.salary_min_usd END AS salary_max_usd,
    j.posted_date,
    j.closed_date,
    CASE WHEN e.employer_id IS NULL THEN 1 ELSE 0 END AS employer_missing
FROM jobs j
LEFT JOIN employers e ON e.employer_id = j.employer_id;
GO

CREATE OR ALTER VIEW v_applications_clean AS
WITH ranked AS (
    SELECT a.*,
           ROW_NUMBER() OVER (PARTITION BY job_id, seeker_id, applied_date
                              ORDER BY application_id) AS rn
    FROM applications a
)
SELECT
    application_id,
    job_id,
    seeker_id,
    applied_date,
    status,
    CASE WHEN hired_date < applied_date THEN NULL ELSE hired_date END AS hired_date,
    CASE WHEN hired_date < applied_date THEN 1 ELSE 0 END AS hired_date_invalid,
    CASE status
        WHEN 'hired'     THEN 4
        WHEN 'offer'     THEN 3
        WHEN 'interview' THEN 2
        WHEN 'reviewed'  THEN 1
        ELSE 0
    END AS stage_reached
FROM ranked
WHERE rn = 1;
GO
