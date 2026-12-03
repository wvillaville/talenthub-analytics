-- 01_data_quality_checks.sql
-- Find data problems BEFORE building any dashboard.
-- Each query returns how many rows break a rule, plus a few examples to inspect.

-- 1) Duplicate applications: same seeker, same job, same day
SELECT 'duplicate_applications' AS check_name, COUNT(*) AS rows_affected
FROM (
    SELECT job_id, seeker_id, applied_date, COUNT(*) AS n
    FROM applications
    GROUP BY job_id, seeker_id, applied_date
    HAVING COUNT(*) > 1
)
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
-- 5) Inconsistent category labels (extra spaces or different case)
SELECT 'category_label_not_standard', COUNT(*)
FROM jobs
WHERE category <> TRIM(category) OR category = UPPER(category);

-- Example rows for the impossible-date problem
SELECT application_id, job_id, seeker_id, applied_date, hired_date
FROM applications
WHERE status = 'hired' AND hired_date < applied_date
LIMIT 10;
