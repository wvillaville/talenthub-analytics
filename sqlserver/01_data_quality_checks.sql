-- 01_data_quality_checks.sql  (SQL Server)
-- Purpose: measure data problems BEFORE building any analysis or dashboard.
-- Each block returns one row (check name + number of rows affected),
-- and UNION ALL stacks them into a single quality report.
-- This script only measures; nothing is changed here. Fixes are in 02_clean_views.sql.
--
-- Checks:
--   1. duplicate_applications       same seeker, same job, same day (extra copies only)
--   2. hired_before_applied         hire date earlier than application date (impossible)
--   3. jobs_without_valid_employer  employer_id not found in employers (orphan rows)
--   4. salary_min_greater_than_max  inverted salary range
--   5. category_label_not_standard  extra spaces or all upper case in category
--
-- Expected result on the generated data: 813, 53, 42, 56, 70.
USE TalentHub;
GO

-- 1) Duplicate applications: same seeker, same job, same day (counts the extra copies)
SELECT 'duplicate_applications' AS check_name,
       SUM(n - 1) AS rows_affected   -- n - 1: count only the extra copies, not the first one
FROM (
    SELECT job_id, seeker_id, applied_date, COUNT(*) AS n
    FROM applications
    GROUP BY job_id, seeker_id, applied_date
    HAVING COUNT(*) > 1
) d
UNION ALL
-- 2) Impossible dates: hired before applying
SELECT 'hired_before_applied', COUNT(*)
FROM applications
WHERE status = 'hired' AND hired_date < applied_date
UNION ALL
-- 3) Orphan jobs: employer_id not found in employers
SELECT 'jobs_without_valid_employer', COUNT(*)
FROM jobs j
LEFT JOIN employers e ON e.employer_id = j.employer_id
WHERE e.employer_id IS NULL
UNION ALL
-- 4) Salary range inverted: min greater than max
SELECT 'salary_min_greater_than_max', COUNT(*)
FROM jobs
WHERE salary_min_usd > salary_max_usd
UNION ALL
-- 5) Inconsistent category labels (extra spaces or all upper case)
--    SQL Server compares text without case by default, so we force a binary collation.
SELECT 'category_label_not_standard', COUNT(*)
FROM jobs
WHERE DATALENGTH(category) <> DATALENGTH(RTRIM(LTRIM(category)))
   OR category COLLATE Latin1_General_BIN = UPPER(category) COLLATE Latin1_General_BIN;

-- Example rows for the impossible-date problem
SELECT TOP 10 application_id, job_id, seeker_id, applied_date, hired_date
FROM applications
WHERE status = 'hired' AND hired_date < applied_date;
