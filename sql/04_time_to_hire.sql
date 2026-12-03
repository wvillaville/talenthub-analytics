-- 04_time_to_hire.sql
-- Median days from application to hire, by category.
-- SQLite has no MEDIAN(), so we rank the values and take the middle one.

WITH hires AS (
    SELECT j.category,
           JULIANDAY(a.hired_date) - JULIANDAY(a.applied_date) AS days_to_hire
    FROM v_applications_clean a
    JOIN v_jobs_clean j ON j.job_id = a.job_id
    WHERE a.status = 'hired' AND a.hired_date IS NOT NULL
),
ranked AS (
    SELECT category, days_to_hire,
           ROW_NUMBER() OVER (PARTITION BY category ORDER BY days_to_hire) AS rn,
           COUNT(*)     OVER (PARTITION BY category)                       AS n
    FROM hires
)
SELECT
    category,
    MAX(n)                       AS hires,
    ROUND(AVG(days_to_hire), 1)  AS median_days_to_hire
FROM ranked
WHERE rn IN ((n + 1) / 2, (n + 2) / 2)   -- middle value (or the two middle values)
GROUP BY category
ORDER BY median_days_to_hire;
