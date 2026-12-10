-- 02_campaign_metrics.sql
-- Q2: campaign KPIs - spend, impressions, clicks, CTR, CPC.
-- Q3: spend linked to outcomes - signups, paying subscribers,
-- cost per signup, cost per paying subscriber (CAC), ROAS.
-- Source: v_clean_ad_spend (see 01_data_quality.sql) and signups.

-- Q2: campaign KPIs
SELECT channel,
       campaign,
       SUM(spend) AS total_spend,
       SUM(impressions) AS total_impressions,
       SUM(clicks) AS total_clicks,
       ROUND(SUM(clicks)::numeric/NULLIF(SUM(impressions), 0)* 100, 2) AS ctr_percent,
       ROUND(SUM(spend) / NULLIF(SUM(clicks), 0), 2) AS cpc
FROM v_clean_ad_spend
GROUP BY channel, campaign
ORDER BY total_spend DESC;
-- Result: generic_search (35.9k) and prospecting_video (33.9k) have the largest spend,
-- brand_search the smallest (10.2k).
-- display_network gets the most impressions (6.6M) but the lowest CTR (0.12%)
-- and the highest CPC (2.10). brand_search has the highest CTR (4.51%).
-- prospecting_video has the cheapest clicks (CPC 0.50).

-- Q3: spend linked to outcomes

-- step 1: outcomes by campaign (user side only)
SELECT channel,
       campaign,
       COUNT(user_id) AS signups, 
       COUNT(user_id) FILTER (WHERE subscription_start_date IS NOT NULL) AS paying_subscribers,
       SUM(revenue_first_90_days) AS revenue_90d
FROM signups 
GROUP BY channel, campaign
ORDER BY revenue_90d DESC;
-- Result: brand_search (19.5k), retargeting (17.4k) and generic_search (16.9k)
-- bring the most 90-day revenue.
-- prospecting_video brings the most signups (6,484) but few paying subscribers (213).
-- display_network: 268 signups, only 8 paying subscribers.

-- step 2: spend linked to outcomes
-- ROAS = 90-day revenue / spend, in % (100% = paid back within 90 days).
-- organic and referral have no spend, so their cost metrics and ROAS are NULL.

WITH metrics AS (
SELECT channel,
       campaign,
       SUM(spend) AS total_spend,
	   SUM(impressions) AS total_impressions,
	   SUM(clicks) AS total_clicks,
	   ROUND(SUM(clicks)/NULLIF(SUM(impressions),0)::numeric * 100.00,2) AS ctr_percent,
	   ROUND(SUM(spend)/NULLIF(SUM(clicks), 0),2) AS cpc
FROM v_clean_ad_spend
GROUP BY channel, campaign 
),
user_outcomes AS (
SELECT channel,
       campaign,
       COUNT(user_id) AS signups, 
       COUNT(user_id) FILTER (WHERE subscription_start_date IS NOT NULL) AS paying_subscribers,
       SUM(revenue_first_90_days) AS revenue_90d
FROM signups 
GROUP BY channel, campaign
)
SELECT uo.channel,
       uo.campaign,
       uo.signups, 
       uo.paying_subscribers, 
       uo.revenue_90d,
       m.total_spend, 
       m.total_impressions,
       m.total_clicks,
       m.ctr_percent,
       m.cpc,
       ROUND(m.total_spend/NULLIF(uo.signups, 0), 2) AS cost_per_signup,
       ROUND(m.total_spend/NULLIF(uo.paying_subscribers, 0), 2) AS cost_per_paying_subscriber,
       ROUND(uo.revenue_90d::numeric/NULLIF(m.total_spend, 0) * 100.00, 2) AS roas_percent
FROM user_outcomes uo
LEFT JOIN metrics m 
ON uo.channel = m.channel AND uo.campaign IS NOT DISTINCT FROM m.campaign
ORDER BY revenue_90d DESC;
-- Result: only brand_search (ROAS 190.9%) and retargeting (134.1%) pay back
-- their spend within 90 days; they also have the lowest cost per paying
-- subscriber (21.93 and 31.07).
-- prospecting_video has the cheapest clicks (CPC 0.50) but ranks 5th of 6
-- by ROAS (25.8%) - cheap clicks do not mean paying customers.
-- display_network is the weakest: ROAS 3.3% ($0.03 back per $1 spent),
-- cost per paying subscriber 2,056.83.
