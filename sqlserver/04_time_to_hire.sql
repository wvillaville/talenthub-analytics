-- 04_time_to_hire.sql  (SQL Server)
-- Median days from application to hire, by category, with PERCENTILE_CONT.
USE TalentHub;
GO
WITH hires AS (
    SELECT j.category,
           DATEDIFF(DAY, a.applied_date, a.hired_date) AS days_to_hire
    FROM v_applications_clean a
    JOIN v_jobs_clean j ON j.job_id = a.job_id
    WHERE a.status = 'hired' AND a.hired_date IS NOT NULL
)
SELECT DISTINCT
    category,
    COUNT(*) OVER (PARTITION BY category) AS hires,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_to_hire)
        OVER (PARTITION BY category)      AS median_days_to_hire
FROM hires
ORDER BY median_days_to_hire;
