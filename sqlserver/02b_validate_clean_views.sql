-- 02b_validate_clean_views.sql  (SQL Server)
-- Proves the clean views fixed the problems found in 01.
-- Expected: 68582, 67769, 0, 0, 8.

USE TalentHub;

SELECT 'raw applications'   AS what, COUNT(*) AS n FROM applications
UNION ALL
SELECT 'clean applications', COUNT(*) FROM v_applications_clean
UNION ALL
SELECT 'inverted salaries left', COUNT(*) FROM v_jobs_clean WHERE salary_min_usd > salary_max_usd
UNION ALL
SELECT 'bad hire dates left', COUNT(*) FROM v_applications_clean WHERE hired_date < applied_date
UNION ALL
SELECT 'distinct categories', COUNT(DISTINCT category) FROM v_jobs_clean;