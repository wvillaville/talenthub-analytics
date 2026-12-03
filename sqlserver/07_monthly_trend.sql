-- 07_monthly_trend.sql  (SQL Server)
USE TalentHub;
GO
WITH monthly AS (
    SELECT FORMAT(applied_date, 'yyyy-MM')                     AS month,
           COUNT(*)                                            AS applications,
           SUM(CASE WHEN status = 'hired' THEN 1 ELSE 0 END)   AS hires
    FROM v_applications_clean
    WHERE applied_date <= '2026-10-31'
    GROUP BY FORMAT(applied_date, 'yyyy-MM')
)
SELECT
    month,
    applications,
    hires,
    CAST(100.0 * (applications - LAG(applications) OVER (ORDER BY month))
         / LAG(applications) OVER (ORDER BY month) AS DECIMAL(6,1)) AS applications_mom_pct
FROM monthly
ORDER BY month;
