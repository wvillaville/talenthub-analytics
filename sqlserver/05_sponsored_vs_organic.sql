-- 05_sponsored_vs_organic.sql  (SQL Server)
-- how worth is sponsored vs organic traffic, in terms of applications and hires?
USE TalentHub;
GO
WITH v AS (SELECT job_id, COUNT(*) AS views FROM job_views GROUP BY job_id), -- views per job
     a AS (SELECT job_id, -- applications and hires per job
                  COUNT(*) AS applications,
                  SUM(CASE WHEN status = 'hired' THEN 1 ELSE 0 END) AS hires
           FROM v_applications_clean GROUP BY job_id),
     s AS (SELECT job_id, SUM(spend_usd) AS spend_usd FROM sponsored_spend GROUP BY job_id) -- spend per job
SELECT
    CASE j.is_sponsored WHEN 1 THEN 'Sponsored' ELSE 'Organic' END AS job_type,
    COUNT(*)                                                          AS jobs,
    CAST(AVG(1.0 * COALESCE(v.views, 0))        AS DECIMAL(8,1))     AS avg_views_per_job,
    CAST(AVG(1.0 * COALESCE(a.applications, 0)) AS DECIMAL(8,1))     AS avg_applications_per_job,
    SUM(COALESCE(a.hires, 0))                                         AS hires,
    CAST(SUM(COALESCE(s.spend_usd, 0)) AS DECIMAL(12,0))              AS total_spend_usd,
    CAST(SUM(s.spend_usd) / NULLIF(SUM(a.applications), 0) AS DECIMAL(10,2)) AS cost_per_application_usd,
    CAST(SUM(s.spend_usd) / NULLIF(SUM(a.hires), 0)        AS DECIMAL(10,2)) AS cost_per_hire_usd
FROM v_jobs_clean j
LEFT JOIN v ON v.job_id = j.job_id
LEFT JOIN a ON a.job_id = j.job_id
LEFT JOIN s ON s.job_id = j.job_id
GROUP BY j.is_sponsored;
