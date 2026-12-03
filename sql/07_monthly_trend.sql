-- 07_monthly_trend.sql
-- Monthly applications and hires, with month-over-month change (LAG).

WITH monthly AS (
    SELECT SUBSTR(applied_date, 1, 7)                  AS month,
           COUNT(*)                                    AS applications,
           SUM(CASE WHEN status = 'hired' THEN 1 END)  AS hires
    FROM v_applications_clean
    WHERE applied_date <= '2026-10-31'   -- analysis period: May to October 2026
    GROUP BY SUBSTR(applied_date, 1, 7)
)
SELECT
    month,
    applications,
    hires,
    ROUND(100.0 * (applications - LAG(applications) OVER (ORDER BY month))
          / LAG(applications) OVER (ORDER BY month), 1) AS applications_mom_pct
FROM monthly
ORDER BY month;
