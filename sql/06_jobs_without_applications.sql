-- 06_jobs_without_applications.sql
-- Jobs open at least 14 days that still have zero applications, by category.

WITH job_apps AS (
    SELECT j.job_id, j.category, j.is_sponsored,
           COUNT(a.application_id) AS applications
    FROM v_jobs_clean j
    LEFT JOIN v_applications_clean a ON a.job_id = j.job_id
    WHERE JULIANDAY(COALESCE(j.closed_date, '2026-10-31')) - JULIANDAY(j.posted_date) >= 14
    GROUP BY j.job_id, j.category, j.is_sponsored
)
SELECT
    category,
    COUNT(*)                                             AS jobs_open_14_days,
    SUM(CASE WHEN applications = 0 THEN 1 ELSE 0 END)    AS jobs_without_applications,
    ROUND(100.0 * SUM(CASE WHEN applications = 0 THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_without_applications
FROM job_apps
GROUP BY category
ORDER BY pct_without_applications DESC;
