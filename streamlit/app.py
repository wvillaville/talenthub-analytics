"""TalentHub Job Marketplace Analytics - Streamlit dashboard.

Same analysis as the Tableau dashboard, built in Python.
Reads the clean CSVs created by export_tableau.py (folder tableau/).

Run from the project folder:
    python -m streamlit run streamlit/app.py
"""
import os

import pandas as pd
import plotly.express as px
import streamlit as st

# ---------------------------------------------------------------------------
# 1. Paths and data loading
# ---------------------------------------------------------------------------
# This file lives in talenthub/streamlit/, so the project folder is one level up.
BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(BASE, "tableau")
DATA_END = pd.Timestamp("2026-10-31")  # last day of the generated data

st.set_page_config(page_title="TalentHub Analytics", layout="wide")


@st.cache_data  # read the CSVs once, not on every click
def load_data():
    jobs = pd.read_csv(os.path.join(DATA, "tableau_jobs.csv"),
                       parse_dates=["posted_date", "closed_date"])
    apps = pd.read_csv(os.path.join(DATA, "tableau_applications.csv"),
                       parse_dates=["applied_date", "hired_date"])
    quality = pd.read_csv(os.path.join(DATA, "tableau_data_quality.csv"))
    return jobs, apps, quality


jobs, apps, quality = load_data()

# ---------------------------------------------------------------------------
# 2. Sidebar filters
# ---------------------------------------------------------------------------
st.sidebar.header("Filters")

all_countries = sorted(jobs["country"].unique())
all_categories = sorted(jobs["category"].unique())

countries = st.sidebar.multiselect("Country", all_countries, default=all_countries)
categories = st.sidebar.multiselect("Category", all_categories, default=all_categories)
job_type = st.sidebar.radio("Job type", ["All", "Sponsored", "Organic"])
work_mode = st.sidebar.radio("Work mode", ["All", "Remote", "On-site"])

# Filter the jobs first, then keep only the applications of those jobs
mask = jobs["country"].isin(countries) & jobs["category"].isin(categories)
if job_type != "All":
    mask &= jobs["is_sponsored"] == (1 if job_type == "Sponsored" else 0)
if work_mode != "All":
    mask &= jobs["is_remote"] == (1 if work_mode == "Remote" else 0)

jobs_f = jobs[mask]
apps_f = apps[apps["job_id"].isin(jobs_f["job_id"])]

st.sidebar.caption(f"{len(jobs_f):,} of {len(jobs):,} jobs selected")

if jobs_f.empty:
    st.warning("No jobs match these filters. Select at least one country and category.")
    st.stop()

# ---------------------------------------------------------------------------
# 3. Header and KPIs
# ---------------------------------------------------------------------------
st.title("TalentHub - Job Marketplace Analytics")
st.caption("Synthetic data, May to October 2026. Built from the clean SQL views.")

views = jobs_f["views"].sum()
applications = jobs_f["applications"].sum()
interviews = jobs_f["interviews"].sum()
hires = jobs_f["hires"].sum()
median_days = apps_f["days_to_hire"].median()

k1, k2, k3, k4, k5, k6 = st.columns(6)
k1.metric("Jobs", f"{len(jobs_f):,}")
k2.metric("Views", f"{views:,}")
k3.metric("Applications", f"{applications:,}")
k4.metric("Hires", f"{hires:,}")
k5.metric("View to apply", f"{applications / views:.1%}" if views else "-")
k6.metric("Median days to hire", f"{median_days:.0f}" if pd.notna(median_days) else "-")

tab_funnel, tab_time, tab_sponsored, tab_zero, tab_trend, tab_quality = st.tabs(
    ["Funnel", "Time to hire", "Sponsored vs organic",
     "Jobs without applications", "Monthly trend", "Data quality"]
)

# ---------------------------------------------------------------------------
# 4. Funnel (same logic as sql/03)
# ---------------------------------------------------------------------------
with tab_funnel:
    funnel = pd.DataFrame({
        "stage": ["Views", "Applications", "Interviews", "Hires"],
        "count": [views, applications, interviews, hires],
    })
    st.plotly_chart(px.funnel(funnel, x="count", y="stage"), width="stretch")

    by_cat = jobs_f.groupby("category")[["views", "applications", "interviews", "hires"]].sum()
    by_cat["view_to_apply_%"] = 100 * by_cat["applications"] / by_cat["views"]
    by_cat["apply_to_interview_%"] = 100 * by_cat["interviews"] / by_cat["applications"]
    by_cat["interview_to_hire_%"] = 100 * by_cat["hires"] / by_cat["interviews"]
    by_cat = by_cat.sort_values("view_to_apply_%", ascending=False).round(1)

    st.subheader("Conversion by category")
    st.dataframe(by_cat, width="stretch")
    st.caption("The big differences are at the top of the funnel. "
               "Once people apply, every category converts at a similar rate.")

# ---------------------------------------------------------------------------
# 5. Time to hire (same logic as sql/04)
# ---------------------------------------------------------------------------
with tab_time:
    hired = apps_f.dropna(subset=["days_to_hire"])  # invalid hire dates are already NULL
    median_by_cat = (hired.groupby("category")["days_to_hire"]
                     .agg(hires="count", median_days="median")
                     .sort_values("median_days")
                     .reset_index())

    left, right = st.columns(2)
    left.plotly_chart(
        px.bar(median_by_cat, x="median_days", y="category", orientation="h",
               title="Median days from application to hire"),
        width="stretch")
    right.plotly_chart(
        px.histogram(hired, x="days_to_hire", nbins=35,
                     title="Distribution of days to hire"),
        width="stretch")
    st.caption("Median instead of average: a few slow hires would pull the average up.")

# ---------------------------------------------------------------------------
# 6. Sponsored vs organic (same logic as sql/05)
# ---------------------------------------------------------------------------
with tab_sponsored:
    summary = (jobs_f.assign(job_type=jobs_f["is_sponsored"].map({1: "Sponsored", 0: "Organic"}))
               .groupby("job_type")
               .agg(jobs=("job_id", "count"),
                    avg_views_per_job=("views", "mean"),
                    avg_applications_per_job=("applications", "mean"),
                    hires=("hires", "sum"),
                    applications=("applications", "sum"),
                    spend_usd=("spend_usd", "sum")))
    summary["cost_per_application_usd"] = summary["spend_usd"] / summary["applications"].where(summary["spend_usd"] > 0)
    summary["cost_per_hire_usd"] = summary["spend_usd"] / summary["hires"].where(summary["spend_usd"] > 0)

    st.dataframe(summary.round(2), width="stretch")

    # Incremental cost: what the money buys beyond what organic jobs get for free
    if {"Sponsored", "Organic"} <= set(summary.index):
        s, o = summary.loc["Sponsored"], summary.loc["Organic"]
        extra_apps = (s["avg_applications_per_job"] - o["avg_applications_per_job"]) * s["jobs"]
        extra_hires = (s["hires"] / s["jobs"] - o["hires"] / o["jobs"]) * s["jobs"]
        c1, c2, c3 = st.columns(3)
        c1.metric("Extra applications per sponsored job",
                  f"{s['avg_applications_per_job'] / o['avg_applications_per_job'] - 1:+.0%}")
        c2.metric("Cost per extra application",
                  f"${s['spend_usd'] / extra_apps:,.0f}" if extra_apps > 0 else "-")
        c3.metric("Cost per extra hire",
                  f"${s['spend_usd'] / extra_hires:,.0f}" if extra_hires > 0 else "-")
        st.caption("Many applications to sponsored jobs would have come anyway. "
                   "The incremental cost counts only the extra ones. "
                   "With real data, an A/B test would confirm the effect.")
    else:
        st.info("Select both sponsored and organic jobs to compare them.")

# ---------------------------------------------------------------------------
# 7. Jobs open 14+ days without applications (same logic as sql/06)
# ---------------------------------------------------------------------------
with tab_zero:
    days_open = (jobs_f["closed_date"].fillna(DATA_END) - jobs_f["posted_date"]).dt.days
    mature = jobs_f[days_open >= 14]
    zero = (mature.assign(no_apps=mature["applications"] == 0)
            .groupby("category")
            .agg(jobs_open_14_days=("job_id", "count"), jobs_without_applications=("no_apps", "sum")))
    zero["pct_without_applications"] = (100 * zero["jobs_without_applications"]
                                        / zero["jobs_open_14_days"]).round(1)
    zero = zero.sort_values("pct_without_applications", ascending=False).reset_index()

    st.plotly_chart(
        px.bar(zero, x="category", y="pct_without_applications",
               title="% of jobs open 14+ days with zero applications"),
        width="stretch")
    st.dataframe(zero, width="stretch", hide_index=True)

# ---------------------------------------------------------------------------
# 8. Monthly trend (same logic as sql/07)
# ---------------------------------------------------------------------------
with tab_trend:
    in_range = apps_f[apps_f["applied_date"] <= DATA_END]
    monthly = (in_range.assign(month=in_range["applied_date"].dt.strftime("%Y-%m"),
                               hired=in_range["status"] == "hired")
               .groupby("month")
               .agg(applications=("application_id", "count"), hires=("hired", "sum"))
               .reset_index())
    monthly["applications_mom_%"] = (100 * monthly["applications"].pct_change()).round(1)  # like LAG()

    st.plotly_chart(
        px.line(monthly, x="month", y=["applications", "hires"], markers=True,
                title="Applications and hires by month of application"),
        width="stretch")
    st.dataframe(monthly, width="stretch", hide_index=True)
    st.caption("October is not a real drop: hires happen 12 to 45 days after applying, "
               "so recent applications have not had time to convert yet.")

# ---------------------------------------------------------------------------
# 9. Data quality (results of sql/01, fixed in sql/02)
# ---------------------------------------------------------------------------
with tab_quality:
    st.dataframe(quality, width="stretch", hide_index=True)
    st.markdown(
        "- **Duplicates:** kept the first copy with `ROW_NUMBER()`\n"
        "- **Hired before applied:** hire date set to NULL and flagged\n"
        "- **Missing employer:** job kept, flagged as `employer_missing`\n"
        "- **Inverted salary:** min and max swapped\n"
        "- **Category labels:** trimmed and mapped to the standard names"
    )
    st.caption("Raw tables are never changed. All fixes live in the clean views.")

