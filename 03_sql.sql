-- 03_conversion_by_source.sql
-- Q4: how often signups turn into paying subscribers -
-- paid campaigns vs organic and referral.
-- Source: signups.

-- Q4: conversion from signup to paying subscriber

WITH table_for AS (
SELECT channel, 
       campaign,
       COUNT(user_id) AS signups, 
       COUNT(user_id) FILTER (WHERE subscription_start_date IS NOT NULL) AS paying_subscribers
FROM signups 
GROUP BY channel, campaign)
SELECT channel,
       campaign, 
	   signups, 
	   paying_subscribers,
       ROUND((paying_subscribers::numeric/NULLIF(signups,0)) * 100.00, 2)
	   AS percent_in_subscription
FROM table_for
ORDER BY percent_in_subscription DESC;
-- Result: referral (19.94%) converts on par with the best paid campaigns -
-- generic_search (21.51%) and brand_search (21.36%).
-- organic (9.83%) converts below most paid campaigns, but well above
-- prospecting_video (3.29%) and display_network (2.99%).
-- All paid campaigns combined: 11.90% (1,698 of 14,266 signups) - pulled down
-- by prospecting_video, which brings the most signups but rarely converts.
