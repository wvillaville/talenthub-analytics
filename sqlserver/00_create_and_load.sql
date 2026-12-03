-- 00_create_and_load.sql  (SQL Server 2017 or later)
-- 1) Copy the "data" folder to C:\talenthub\data\ (or change @path below).
-- 2) Run this whole script once in SSMS.

IF DB_ID('TalentHub') IS NULL CREATE DATABASE TalentHub;
GO
USE TalentHub;
GO

DROP TABLE IF EXISTS sponsored_spend, applications, job_views, job_seekers, jobs, employers;
GO

CREATE TABLE employers (
    employer_id   INT PRIMARY KEY,
    employer_name NVARCHAR(100),
    industry      NVARCHAR(50),
    company_size  NVARCHAR(20),
    country       CHAR(2)
);
CREATE TABLE jobs (
    job_id         INT PRIMARY KEY,
    employer_id    INT,              -- no foreign key on purpose: the raw data has orphan rows
    title          NVARCHAR(100),
    category       NVARCHAR(50),
    country        CHAR(2),
    is_remote      BIT,
    salary_min_usd DECIMAL(12,2),
    salary_max_usd DECIMAL(12,2),
    is_sponsored   BIT,
    posted_date    DATE,
    closed_date    DATE NULL
);
CREATE TABLE job_seekers (
    seeker_id        INT PRIMARY KEY,
    country          CHAR(2),
    years_experience INT,
    signup_date      DATE
);
CREATE TABLE job_views (
    view_id   INT PRIMARY KEY,
    job_id    INT,
    seeker_id INT,
    view_date DATE
);
CREATE TABLE applications (
    application_id INT PRIMARY KEY,
    job_id         INT,
    seeker_id      INT,
    applied_date   DATE,
    status         NVARCHAR(20),
    hired_date     DATE NULL
);
CREATE TABLE sponsored_spend (
    job_id     INT,
    spend_date DATE,
    spend_usd  DECIMAL(10,2)
);
GO

DECLARE @path NVARCHAR(200) = N'C:\talenthub\data\';
DECLARE @t NVARCHAR(50), @sql NVARCHAR(MAX);
DECLARE c CURSOR FOR SELECT name FROM (VALUES ('employers'),('jobs'),('job_seekers'),('job_views'),('applications'),('sponsored_spend')) v(name);
OPEN c; FETCH NEXT FROM c INTO @t;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'BULK INSERT ' + @t + N' FROM ''' + @path + @t + N'.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0a'', KEEPNULLS, TABLOCK);';
    EXEC sp_executesql @sql; -- Dynamic SQL insertion
    --PRINT @sql;
    FETCH NEXT FROM c INTO @t;  
    END
CLOSE c; DEALLOCATE c;
GO

CREATE INDEX ix_views_job ON job_views(job_id);
CREATE INDEX ix_apps_job  ON applications(job_id);
CREATE INDEX ix_spend_job ON sponsored_spend(job_id);
GO

-- Check the row counts
SELECT 'employers' t, COUNT(*) n FROM employers UNION ALL
SELECT 'jobs', COUNT(*) FROM jobs UNION ALL
SELECT 'job_seekers', COUNT(*) FROM job_seekers UNION ALL
SELECT 'job_views', COUNT(*) FROM job_views UNION ALL
SELECT 'applications', COUNT(*) FROM applications UNION ALL
SELECT 'sponsored_spend', COUNT(*) FROM sponsored_spend;
