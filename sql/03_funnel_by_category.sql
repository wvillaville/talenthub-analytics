-- 03_funnel_by_category.sql
-- Funnel: views -> applications -> interviews -> hires, with conversion at each step.

WITH views AS (
    SELECT j.category, COUNT(*) AS views
    FROM job_views v
    JOIN v_jobs_clean j ON j.job_id = v.job_id
    GROUP BY j.category
),
apps AS (
    SELECT j.category,
           COUNT(*)                                        AS applications,
           SUM(CASE WHEN a.stage_reached >= 2 THEN 1 END)  AS interviews,
           SUM(CASE WHEN a.status = 'hired' THEN 1 END)    AS hires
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
    ROUND(100.0 * a.applications / v.views, 1)        AS view_to_apply_pct,
    ROUND(100.0 * a.interviews  / a.applications, 1)  AS apply_to_interview_pct,
    ROUND(100.0 * a.hires       / a.interviews, 1)    AS interview_to_hire_pct
FROM views v
JOIN apps a ON a.category = v.category
ORDER BY view_to_apply_pct DESC;
