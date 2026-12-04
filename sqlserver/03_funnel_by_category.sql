-- 03_funnel_by_category.sql  (SQL Server)
USE TalentHub;
GO
-- Count the number of views, applications, interviews, and hires by category.
WITH views AS (
    SELECT j.category, COUNT(*) AS views
    FROM job_views v
    JOIN v_jobs_clean j ON j.job_id = v.job_id
    GROUP BY j.category
),
-- Count the number of applications, interviews, and hires by category.
apps AS (
    SELECT j.category,
           COUNT(*)                                             AS applications,
           SUM(CASE WHEN a.stage_reached >= 2 THEN 1 ELSE 0 END) AS interviews,
           SUM(CASE WHEN a.status = 'hired' THEN 1 ELSE 0 END)   AS hires
    FROM v_applications_clean a
    JOIN v_jobs_clean j ON j.job_id = a.job_id
    GROUP BY j.category
)
SELECT
    v.category,
    v.views,
    a.applications,
    a.interviews,
    a.hires,
    CAST(100.0 * a.applications / v.views        AS DECIMAL(5,1)) AS view_to_apply_pct,
    CAST(100.0 * a.interviews  / a.applications  AS DECIMAL(5,1)) AS apply_to_interview_pct,
    CAST(100.0 * a.hires       / a.interviews    AS DECIMAL(5,1)) AS interview_to_hire_pct
FROM views v
JOIN apps a ON a.category = v.category
ORDER BY view_to_apply_pct DESC;



