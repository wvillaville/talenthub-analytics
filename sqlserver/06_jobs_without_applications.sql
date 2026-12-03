-- 06_jobs_without_applications.sql  (SQL Server)
USE TalentHub;
GO
WITH job_apps AS (
    SELECT j.job_id, j.category,
           COUNT(a.application_id) AS applications
    FROM v_jobs_clean j
    LEFT JOIN v_applications_clean a ON a.job_id = j.job_id
    WHERE DATEDIFF(DAY, j.posted_date, COALESCE(j.closed_date, '2026-10-31')) >= 14
    GROUP BY j.job_id, j.category
)
SELECT
    category,
    COUNT(*)                                              AS jobs_open_14_days,
    SUM(CASE WHEN applications = 0 THEN 1 ELSE 0 END)     AS jobs_without_applications,
    CAST(100.0 * SUM(CASE WHEN applications = 0 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_without_applications
FROM job_apps
GROUP BY category
ORDER BY pct_without_applications DESC;
