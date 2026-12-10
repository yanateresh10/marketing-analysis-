-- 01_data_quality.sql
-- Data quality checks before analysis:
-- duplicates, missing values, consistent names across tables,
-- data coverage and completeness of recent cohorts.

-- Rename "date" (reserved word) to spend_date.
ALTER TABLE ad_spend
RENAME COLUMN date TO spend_date;

-- 1. Duplicates in raw data

-- Check 1: full-row duplicates in ad_spend
SELECT spend_date, channel, campaign, impressions, clicks, spend,
       COUNT(*) AS row_quantity FROM ad_spend 
GROUP BY spend_date, channel, campaign, impressions, clicks, spend
HAVING COUNT(*) > 1; 
-- Result: duplicates found -> removed in clean view (section 3)

-- Check 2: full-row duplicates in signups
SELECT user_id, signup_date, channel, campaign, 
       subscription_start_date, plan, revenue_first_90_days,
       COUNT(*) AS row_quantity
FROM signups 
GROUP BY user_id, signup_date, channel, campaign,
       subscription_start_date, plan, revenue_first_90_days
HAVING COUNT(*) > 1;
-- Result: none found

-- Check 3: one row per user in signups
SELECT COUNT(user_id) AS total_rows,
       COUNT(DISTINCT user_id) as unique_users
FROM signups;
-- Result: no repeated users

-- 2. Missing values

-- Check 4: missing values in ad_spend
SELECT 
    COUNT(*) - COUNT(spend_date) AS spend_date_nulls,
    COUNT(*) - COUNT(channel) AS channel_nulls,
    COUNT(*) - COUNT(campaign) AS campaign_nulls,
    COUNT(*) - COUNT(spend) AS spend_nulls,
	COUNT(*) - COUNT(clicks) AS clicks_nulls,
    COUNT(*) - COUNT(impressions) AS impressions_nulls
FROM ad_spend;
-- Result: no missing values.

-- Check 5: missing key fields in signups
SELECT * from signups
WHERE user_id IS NULL
      OR channel IS NULL
      OR signup_date IS NULL;
-- Result: none found,
-- campaign is NULL for organic and referral by design.

-- 3. Clean view

-- Removes duplicates, standardises channel names.
CREATE OR REPLACE VIEW v_clean_ad_spend AS
SELECT DISTINCT 
    spend_date,
    LOWER(REPLACE(TRIM(channel), ' ', '_')) AS channel, 
    campaign,                  
    spend,                                        
    impressions,                                  
    clicks
FROM ad_spend;

-- Rows removed by cleaning
SELECT (SELECT COUNT(*) FROM ad_spend) 
     - (SELECT COUNT(*) FROM v_clean_ad_spend) AS removed_rows;
-- Result: 7 duplicate rows removed

-- Verify: one row per date / channel / campaign after cleaning
SELECT spend_date, channel, campaign, COUNT(*) AS count_rows
FROM v_clean_ad_spend
GROUP BY spend_date, channel, campaign
HAVING COUNT(*) > 1;
-- Result: no duplicates 

-- 4. Consistency between tables

-- Check 6: channel names match signups
SELECT DISTINCT channel FROM signups;
SELECT DISTINCT channel FROM v_clean_ad_spend;
-- Result: channel names match between tables after cleaning
-- Organic and referral appear only in signups (expected)

-- Check 7: campaigns with spend but no signups
SELECT channel, campaign FROM v_clean_ad_spend
EXCEPT
SELECT channel, campaign from signups;

-- Check 8: Paid campaigns with signups but no spend
SELECT channel, campaign FROM signups
WHERE channel NOT IN ('organic', 'referral')
EXCEPT
SELECT channel, campaign FROM v_clean_ad_spend;
-- Result: both checks return no rows -
-- every paid campaign appears in both tables, so joins lose nothing.

-- 5. Date coverage and completeness of recent cohorts

-- Check 9: both tables cover the same period
SELECT MIN(signup_date), MAX(signup_date) FROM signups;
SELECT MIN(spend_date),  MAX(spend_date)  FROM v_clean_ad_spend;
-- Result: Both cover 2025-01-01 to 2025-06-30

-- Check 10: are recent cohorts complete?

-- Last observed subscription date
SELECT MAX(subscription_start_date) FROM signups;
-- Result: 2025-07-13

-- Days from signup to subscription 
SELECT
  percentile_cont(0.5) WITHIN GROUP (ORDER BY subscription_start_date - signup_date) AS median_days,
  percentile_cont(0.9) WITHIN GROUP (ORDER BY subscription_start_date - signup_date) AS p90_days
FROM signups
WHERE subscription_start_date IS NOT NULL;
-- Result: median 2 days, p90 8 days

-- Average 90-day revenue per paying user by signup month
SELECT
  date_trunc('month', signup_date)::date AS signup_month,
  COUNT(*) FILTER (WHERE subscription_start_date IS NOT NULL) AS paying_users,
  ROUND(AVG(revenue_first_90_days)
        FILTER (WHERE subscription_start_date IS NOT NULL), 2) AS avg_revenue_per_payer
FROM signups
GROUP BY 1
ORDER BY 1;
-- Result: revenue per payer stable Jan-May (41-42), June slightly lower (39.03)
-- Conclusion: subscriptions are observed 13 days past the period end and
-- 90% of users subscribe within 8 days, so the June cohort is effectively
-- complete. Monthly trends are not an artefact of a truncated window.
