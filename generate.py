"""Genera datos sintéticos de un portal de empleos ficticio (TalentHub).
Todo es inventado. Semilla fija para que los resultados sean reproducibles."""
import sqlite3, os, csv
import numpy as np, pandas as pd

rng = np.random.default_rng(42)
OUT = os.path.dirname(os.path.abspath(__file__))
START, END = pd.Timestamp("2026-05-01"), pd.Timestamp("2026-10-31")
DAYS = (END - START).days + 1

countries = ["US", "CA", "UK", "DE", "MX", "BR", "IN", "CR"]
c_w = [0.32, 0.08, 0.12, 0.09, 0.12, 0.11, 0.12, 0.04]
industries = ["Technology", "Healthcare", "Finance", "Retail", "Manufacturing", "Logistics", "Education", "Hospitality"]
categories = {"Data & Analytics": (60, 120), "Software Engineering": (80, 160), "Sales": (40, 90), "Customer Support": (30, 55),
              "Healthcare": (45, 110), "Finance & Accounting": (50, 110), "Operations": (40, 85), "Marketing": (45, 100)}
cat_names = list(categories)
cat_pop = np.array([0.10, 0.14, 0.15, 0.16, 0.12, 0.10, 0.12, 0.11])
cat_apply = {"Data & Analytics": 0.14, "Software Engineering": 0.10, "Sales": 0.16, "Customer Support": 0.22,
             "Healthcare": 0.09, "Finance & Accounting": 0.12, "Operations": 0.15, "Marketing": 0.13}
country_pay = {"US": 1.0, "CA": 0.85, "UK": 0.8, "DE": 0.8, "MX": 0.3, "BR": 0.3, "IN": 0.2, "CR": 0.3}

# employers
n_emp = 450
employers = pd.DataFrame({
    "employer_id": np.arange(1, n_emp + 1),
    "employer_name": [f"Company {i:03d}" for i in range(1, n_emp + 1)],
    "industry": rng.choice(industries, n_emp),
    "company_size": rng.choice(["1-50", "51-200", "201-1000", "1000+"], n_emp, p=[0.35, 0.3, 0.22, 0.13]),
    "country": rng.choice(countries, n_emp, p=c_w),
})

# jobs
n_jobs = 7000
emp_ids = rng.integers(1, n_emp + 1, n_jobs)
cats = rng.choice(cat_names, n_jobs, p=cat_pop / cat_pop.sum())
posted = START + pd.to_timedelta(rng.integers(0, DAYS - 10, n_jobs), unit="D")
open_days = rng.integers(14, 75, n_jobs)
closed = posted + pd.to_timedelta(open_days, unit="D")
closed = pd.Series(closed).where(closed <= END, pd.NaT)  # still open
jcountry = employers.set_index("employer_id").loc[emp_ids, "country"].to_numpy()
lo = np.array([categories[c][0] for c in cats]) * np.array([country_pay[c] for c in jcountry]) * 1000
smin = np.round(lo * rng.uniform(0.9, 1.2, n_jobs), -3)
smax = np.round(smin * rng.uniform(1.15, 1.6, n_jobs), -3)
jobs = pd.DataFrame({
    "job_id": np.arange(1, n_jobs + 1), "employer_id": emp_ids,
    "title": [f"{c} - Level {rng.integers(1, 4)}" for c in cats], "category": cats, "country": jcountry,
    "is_remote": rng.random(n_jobs) < 0.28, "salary_min_usd": smin, "salary_max_usd": smax,
    "is_sponsored": rng.random(n_jobs) < 0.35, "posted_date": posted, "closed_date": closed,
})

# job seekers
n_seek = 70000
seekers = pd.DataFrame({
    "seeker_id": np.arange(1, n_seek + 1),
    "country": rng.choice(countries, n_seek, p=c_w),
    "years_experience": np.clip(rng.gamma(2.2, 3.0, n_seek).round(), 0, 35).astype(int),
    "signup_date": START - pd.to_timedelta(rng.integers(0, 900, n_seek), unit="D"),
})

# views + applications
view_rows, app_rows = [], []
vid = aid = 0
status_flow = ["submitted", "reviewed", "interview", "offer", "hired"]
for j in jobs.itertuples(index=False):
    end = j.closed_date if pd.notna(j.closed_date) else END
    span = max((end - j.posted_date).days, 1)
    full = max((j.posted_date + pd.Timedelta(days=75) - j.posted_date).days, 1) if pd.isna(j.closed_date) else span
    base = rng.gamma(2.0, 30) * (1.8 if j.is_sponsored else 1.0) * (span / full if pd.isna(j.closed_date) else 1.0)
    n_views = int(base) if rng.random() > 0.04 else 0  # some jobs get no traffic
    if n_views == 0:
        continue
    vs = rng.integers(1, n_seek + 1, n_views)
    vdates = j.posted_date + pd.to_timedelta(rng.integers(0, span, n_views), unit="D")
    p_apply = cat_apply[j.category] * (1.15 if j.is_remote else 1.0)
    applied = rng.random(n_views) < p_apply
    for s, d, a in zip(vs, vdates, applied):
        vid += 1
        view_rows.append((vid, int(j.job_id), int(s), d.date().isoformat()))
        if not a:
            continue
        aid += 1
        adate = min(d + pd.Timedelta(days=int(rng.integers(0, 3))), END)
        r = rng.random()
        stage = 0 if r < 0.55 else 1 if r < 0.85 else 2 if r < 0.95 else 3 if r < 0.98 else 4
        final = status_flow[stage]
        if stage < 4 and rng.random() < 0.6 and (end - adate).days > 10:
            final = "rejected"
        hired = adate + pd.Timedelta(days=int(rng.integers(12, 45))) if final == "hired" else pd.NaT
        app_rows.append((aid, int(j.job_id), int(s), adate.date().isoformat(), final,
                         hired.date().isoformat() if pd.notna(hired) else None))

views = pd.DataFrame(view_rows, columns=["view_id", "job_id", "seeker_id", "view_date"])
apps = pd.DataFrame(app_rows, columns=["application_id", "job_id", "seeker_id", "applied_date", "status", "hired_date"])

# sponsored spend (daily, per sponsored job)
sp_rows = []
for j in jobs[jobs.is_sponsored].itertuples(index=False):
    end = j.closed_date if pd.notna(j.closed_date) else END
    for d in pd.date_range(j.posted_date, end, freq="D"):
        sp_rows.append((int(j.job_id), d.date().isoformat(), round(float(rng.gamma(2.5, 4.0)), 2)))
spend = pd.DataFrame(sp_rows, columns=["job_id", "spend_date", "spend_usd"])

# ---- deliberate data quality issues (to find and fix) ----
dup = apps.sample(frac=0.012, random_state=1).copy()
dup["application_id"] = np.arange(apps.application_id.max() + 1, apps.application_id.max() + 1 + len(dup))
apps = pd.concat([apps, dup], ignore_index=True)                       # 1) duplicate applications
hired_idx = apps.index[apps.status == "hired"]
bad = rng.choice(hired_idx, size=max(1, int(len(hired_idx) * 0.04)), replace=False)
apps.loc[bad, "hired_date"] = (pd.to_datetime(apps.loc[bad, "applied_date"]) - pd.to_timedelta(rng.integers(1, 20, len(bad)), unit="D")).dt.date.astype(str)  # 2) hired before applying
orph = jobs.sample(frac=0.006, random_state=2).index
jobs.loc[orph, "employer_id"] = jobs.loc[orph, "employer_id"] + 9000    # 3) jobs whose employer does not exist
inv = jobs.sample(frac=0.008, random_state=3).index
jobs.loc[inv, ["salary_min_usd", "salary_max_usd"]] = jobs.loc[inv, ["salary_max_usd", "salary_min_usd"]].to_numpy()  # 4) salary min > max
cs = jobs.sample(frac=0.01, random_state=4).index
jobs.loc[cs, "category"] = jobs.loc[cs, "category"].str.upper() + " "  # 5) inconsistent category labels

for df, c in [(jobs, ["posted_date", "closed_date"]), (seekers, ["signup_date"])]:
    for col in c:
        df[col] = pd.to_datetime(df[col]).dt.date.astype("string")
jobs["is_remote"] = jobs.is_remote.astype(int); jobs["is_sponsored"] = jobs.is_sponsored.astype(int)

tables = {"employers": employers, "jobs": jobs, "job_seekers": seekers, "job_views": views,
          "applications": apps, "sponsored_spend": spend}
os.makedirs(os.path.join(OUT, "data"), exist_ok=True)
db = os.path.join(OUT, "talenthub.sqlite")
if os.path.exists(db):
    os.remove(db)
con = sqlite3.connect(db)
for name, df in tables.items():
    df.to_csv(os.path.join(OUT, "data", f"{name}.csv"), index=False, quoting=csv.QUOTE_MINIMAL, lineterminator="\n")
    df.to_sql(name, con, index=False)
    print(f"{name:16s} {len(df):>8,d} rows")
for s in ["CREATE INDEX ix_views_job ON job_views(job_id)", "CREATE INDEX ix_apps_job ON applications(job_id)",
          "CREATE INDEX ix_spend_job ON sponsored_spend(job_id)"]:
    con.execute(s)
con.commit()
con.close()
