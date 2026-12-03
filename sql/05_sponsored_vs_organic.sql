-- 05_sponsored_vs_organic.sql
-- Do sponsored jobs bring more applications, and what does each one cost?
-- Aggregate each table once, then join (much faster than one subquery per job).

WITH v AS (SELECT job_id, COUNT(*) AS views FROM job_views GROUP BY job_id),
     a AS (SELECT job_id,
                  COUNT(*) AS applications,
                  SUM(CASE WHEN status = 'hired' THEN 1 ELSE 0 END) AS hires
           FROM v_applications_clean GROUP BY job_id),
     s AS (SELECT job_id, SUM(spend_usd) AS spend_usd FROM sponsored_spend GROUP BY job_id)
SELECT
    CASE j.is_sponsored WHEN 1 THEN 'Sponsored' ELSE 'Organic' END AS job_type,
    COUNT(*)                                         AS jobs,
    ROUND(AVG(COALESCE(v.views, 0)), 1)              AS avg_views_per_job,
    ROUND(AVG(COALESCE(a.applications, 0)), 1)       AS avg_applications_per_job,
    SUM(COALESCE(a.hires, 0))                        AS hires,
    ROUND(SUM(COALESCE(s.spend_usd, 0)), 0)          AS total_spend_usd,
    ROUND(SUM(s.spend_usd) / NULLIF(SUM(a.applications), 0), 2) AS cost_per_application_usd,
    ROUND(SUM(s.spend_usd) / NULLIF(SUM(a.hires), 0), 2)        AS cost_per_hire_usd
FROM v_jobs_clean j
LEFT JOIN v ON v.job_id = j.job_id
LEFT JOIN a ON a.job_id = j.job_id
LEFT JOIN s ON s.job_id = j.job_id
GROUP BY j.is_sponsored;
-- Organic jobs have no spend, so their cost columns come back empty (NULL) on purpose.
