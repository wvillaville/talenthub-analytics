"""Export clean, analysis-ready CSVs for Tableau and Streamlit.

Reads talenthub.sqlite (created by generate.py), builds the clean views
from sql/02_clean_views.sql and writes three files to tableau/:

  tableau_jobs.csv          one row per job, with views, applications,
                            interviews, hires and sponsored spend
  tableau_applications.csv  one row per clean application, with job details
                            and days to hire
  tableau_data_quality.csv  the five data quality checks from sql/01

Run after generate.py:  python export_tableau.py
"""
import os
import sqlite3

import pandas as pd

BASE = os.path.dirname(os.path.abspath(__file__))
DB = os.path.join(BASE, "talenthub.sqlite")
SQL_DIR = os.path.join(BASE, "sql")
OUT = os.path.join(BASE, "tableau")

JOBS_SQL = """
WITH v AS (SELECT job_id, COUNT(*) AS views FROM job_views GROUP BY job_id),
     a AS (SELECT job_id,
                  COUNT(*)                                           AS applications,
                  SUM(CASE WHEN stage_reached >= 2 THEN 1 ELSE 0 END) AS interviews,
                  SUM(CASE WHEN status = 'hired' THEN 1 ELSE 0 END)   AS hires
           FROM v_applications_clean GROUP BY job_id),
     s AS (SELECT job_id, SUM(spend_usd) AS spend_usd FROM sponsored_spend GROUP BY job_id)
SELECT j.*,
       COALESCE(v.views, 0)        AS views,
       COALESCE(a.applications, 0) AS applications,
       COALESCE(a.interviews, 0)   AS interviews,
       COALESCE(a.hires, 0)        AS hires,
       ROUND(COALESCE(s.spend_usd, 0), 2) AS spend_usd
FROM v_jobs_clean j
LEFT JOIN v ON v.job_id = j.job_id
LEFT JOIN a ON a.job_id = j.job_id
LEFT JOIN s ON s.job_id = j.job_id
ORDER BY j.job_id
"""

APPLICATIONS_SQL = """
SELECT a.application_id, a.job_id, a.seeker_id, a.applied_date, a.status,
       a.stage_reached, a.hired_date,
       CAST(julianday(a.hired_date) - julianday(a.applied_date) AS INTEGER) AS days_to_hire,
       j.category, j.country, j.is_remote, j.is_sponsored, j.industry
FROM v_applications_clean a
JOIN v_jobs_clean j ON j.job_id = a.job_id
ORDER BY a.application_id
"""


def read_sql_file(name):
    with open(os.path.join(SQL_DIR, name), encoding="utf-8") as f:
        return f.read()


def main():
    os.makedirs(OUT, exist_ok=True)
    con = sqlite3.connect(DB)

    # 1) Build the clean views (same script used in the SQL analysis)
    con.executescript(read_sql_file("02_clean_views.sql"))

    # 2) Data quality summary: first query of 01 (the example rows are skipped)
    dq_sql = read_sql_file("01_data_quality_checks.sql").split(";")[0]
    exports = {
        "tableau_data_quality.csv": dq_sql,
        "tableau_jobs.csv": JOBS_SQL,
        "tableau_applications.csv": APPLICATIONS_SQL,
    }

    # 3) Run each query and save it as CSV
    for file_name, sql in exports.items():
        df = pd.read_sql_query(sql, con)
        df.to_csv(os.path.join(OUT, file_name), index=False)
        print(f"{file_name:<28} {len(df):>7,} rows")

    con.close()


if __name__ == "__main__":
    main()
