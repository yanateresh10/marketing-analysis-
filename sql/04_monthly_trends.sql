-- 04_monthly_trends.sql
-- Q5: how performance changed over the six months,
-- and which campaigns stopped running.
-- Source: v_clean_ad_spend (see 01_data_quality.sql) and signups.

-- Q5, step 1: monthly spend and outcomes by campaign
-- Signups are assigned to their signup month; cohorts are complete (Check 10 in 01).
-- organic and referral have no spend, so their CAC and ROAS are NULL.

WITH monthly_spend AS (
SELECT date_trunc('month', spend_date)::date AS month,
       channel,
       campaign,
       SUM(spend) AS spend,
       SUM(clicks) AS clicks
FROM v_clean_ad_spend
GROUP BY 1, 2, 3
),
monthly_signups AS (
SELECT date_trunc('month', signup_date)::date AS month,
       channel,
       campaign,
       COUNT(user_id) AS signups,
       COUNT(user_id) FILTER (WHERE subscription_start_date IS NOT NULL) AS paying_subscribers,
       SUM(revenue_first_90_days) AS revenue
FROM signups
GROUP BY 1, 2, 3
)
SELECT COALESCE(s.month, u.month) AS month,
	   to_char(COALESCE(s.month, u.month), 'FMMonth YYYY') AS month_name,
	   COALESCE(s.channel, u.channel) AS channel,
       COALESCE(s.campaign, u.campaign) AS campaign,
       s.spend,
       u.signups,
       u.paying_subscribers,
       ROUND(u.paying_subscribers::numeric/NULLIF(u.signups, 0) * 100, 2) AS conversion_percent,
       ROUND(s.spend/NULLIF(u.paying_subscribers, 0), 2) AS cac,
       ROUND(u.revenue::numeric/NULLIF(s.spend, 0) * 100, 2) AS roas_percent
FROM monthly_spend s
FULL OUTER JOIN monthly_signups u
ON s.month = u.month 
AND s.channel = u.channel 
AND s.campaign IS NOT DISTINCT FROM u.campaign
ORDER BY channel, campaign, month;
-- Result:
-- display_network: spend ~3.5-3.9K/month in Jan-Apr, stopped on 2025-05-14
-- (see query below). ROAS stayed at 0-6% every month.
-- finance_blogs is declining: ROAS 50.0% (Jan) -> 36.3% (Jun), conversion
-- 20.4% -> 15.7%, CAC 80.5 -> 109.0.
-- brand_search (ROAS 174-202%) and retargeting (120-144%) are stable and pay back
-- every month,
-- both are at their 6-month low in June (174.0% and 120.5%) - worth monitoring.
-- generic_search is stable at 46-52% ROAS (dip to 36.3% in May), never pays back.
-- prospecting_video improved after January (ROAS 16.5% -> 27-29%, CAC 226.5 -> 145-157)
-- but conversion stays around 3.3-3.7%.

-- Q5, step 2: campaign run dates (detect campaigns that stopped running)

SELECT 
    channel,
    campaign,
    MIN(spend_date) AS start_date,
    MAX(spend_date) AS last_spend_date,
    COUNT(DISTINCT spend_date) AS active_days
FROM v_clean_ad_spend
GROUP BY channel, campaign
ORDER BY last_spend_date ASC;
-- Result: display_network stopped on 2025-05-14 after 134 consecutive days.
-- Its daily spend stayed at about 120 until the end (April: 3,610 / 30 days,
-- May: 1,660 / 14 days), so the lower May total reflects the stop, not a budget cut.
-- All other campaigns ran the full period: 2025-01-01 to 2025-06-30, 181 days.
