-- 09_analysis_queries.sql
-- The analysis queries behind every result in the project.
-- Run in fraud_warehouse after scripts 01-08. Each query returns its own result:
-- in the Fabric editor, switch between them with the Result dropdown.


-- =====================================================================
-- Headline KPIs: how big is the fraud problem? (read from the Lakehouse table)
-- =====================================================================

-- Q1: fraud rate by count and by value
SELECT
    COUNT(*)                                              AS total_payments,
    SUM(isFraud)                                          AS fraud_payments,
    CAST(100.0 * SUM(isFraud) / COUNT(*) AS DECIMAL(5,2)) AS fraud_rate_by_count_pct,
    ROUND(SUM(TransactionAmt), 0)                         AS total_amount_usd,
    ROUND(SUM(CASE WHEN isFraud = 1 THEN TransactionAmt ELSE 0 END), 0) AS fraud_amount_usd,
    ROUND(100.0 * SUM(CASE WHEN isFraud = 1 THEN TransactionAmt ELSE 0 END)
          / SUM(TransactionAmt), 2)                       AS fraud_rate_by_value_pct
FROM fraud_lakehouse.dbo.gold_features;

-- Q2: typical fraud amount vs typical genuine amount
SELECT DISTINCT
    CASE WHEN isFraud = 1 THEN 'Fraud' ELSE 'Genuine' END AS payment_type,
    ROUND(AVG(TransactionAmt) OVER (PARTITION BY isFraud), 2) AS avg_amount_usd,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY TransactionAmt)
          OVER (PARTITION BY isFraud), 2)                    AS median_amount_usd
FROM fraud_lakehouse.dbo.gold_features;


-- =====================================================================
-- 04 - Where is fraud concentrated? (vw_risk_by_segment)
-- =====================================================================

SELECT *
FROM dbo.vw_risk_by_segment
ORDER BY segment_type, lift DESC;


-- =====================================================================
-- 05 - How much review effort catches how much fraud money? (vw_fraud_concentration)
-- =====================================================================

-- Q1: how much of the business must be reviewed to catch 50% / 80% of fraud $?
SELECT '50% of fraud $' AS target,
       MIN(segment_rank)           AS segments_needed,
       MIN(cum_share_payments_pct) AS pct_of_payments_to_review
FROM dbo.vw_fraud_concentration
WHERE cum_share_fraud_usd_pct >= 50
UNION ALL
SELECT '80% of fraud $',
       MIN(segment_rank),
       MIN(cum_share_payments_pct)
FROM dbo.vw_fraud_concentration
WHERE cum_share_fraud_usd_pct >= 80;

-- Q2: the 10 riskiest micro-segments big enough to trust
SELECT TOP 10 *
FROM dbo.vw_fraud_concentration
WHERE payments >= 100          -- ignore tiny segments (too small to judge)
ORDER BY segment_rank;


-- =====================================================================
-- 06 - What happens on a card before fraud? (vw_card_journey)
-- =====================================================================

-- Q1: fraud rate by time since the card's previous payment
SELECT gap_band,
       COUNT(*)      AS payments,
       SUM(is_fraud) AS fraud_payments,
       CAST(100.0 * SUM(is_fraud) / COUNT(*) AS DECIMAL(6,2)) AS fraud_rate_pct
FROM dbo.vw_card_journey
GROUP BY gap_band
ORDER BY gap_band;

-- Q2: does fraud follow fraud on the same card?
SELECT CASE WHEN prev_is_fraud = 1 THEN 'Previous payment was fraud'
            WHEN prev_is_fraud = 0 THEN 'Previous payment was genuine'
            ELSE 'No previous payment' END AS previous_payment,
       COUNT(*) AS payments,
       CAST(100.0 * SUM(is_fraud) / COUNT(*) AS DECIMAL(6,2)) AS fraud_rate_pct
FROM dbo.vw_card_journey
GROUP BY prev_is_fraud;

-- Q3: fraud rate by amount jump vs the previous payment
WITH b AS (
    SELECT is_fraud,
           CASE WHEN amount_vs_prev IS NULL THEN '0. No previous payment'
                WHEN amount_vs_prev < 0.5   THEN '1. Much smaller (<0.5x)'
                WHEN amount_vs_prev < 2     THEN '2. Similar (0.5-2x)'
                WHEN amount_vs_prev < 5     THEN '3. Bigger (2-5x)'
                ELSE '4. Much bigger (5x+)' END AS amount_jump
    FROM dbo.vw_card_journey
)
SELECT amount_jump,
       COUNT(*) AS payments,
       CAST(100.0 * SUM(is_fraud) / COUNT(*) AS DECIMAL(6,2)) AS fraud_rate_pct
FROM b
GROUP BY amount_jump
ORDER BY amount_jump;


-- =====================================================================
-- 07 - Are rapid-fire bursts risky? (vw_card_bursts)
-- =====================================================================

-- Q1: fraud rate by burst size
WITH b AS (
    SELECT is_fraud,
           CASE WHEN burst_size = 1   THEN '1. Single payment'
                WHEN burst_size <= 3  THEN '2. 2-3 payments'
                WHEN burst_size <= 10 THEN '3. 4-10 payments'
                WHEN burst_size <= 50 THEN '4. 11-50 payments'
                ELSE '5. More than 50 payments' END AS burst_band
    FROM dbo.vw_card_bursts
)
SELECT burst_band,
       COUNT(*)      AS payments,
       SUM(is_fraud) AS fraud_payments,
       CAST(100.0 * SUM(is_fraud) / COUNT(*) AS DECIMAL(6,2)) AS fraud_rate_pct
FROM b
GROUP BY burst_band
ORDER BY burst_band;

-- Q2: how many bursts, and how many contain fraud
SELECT COUNT(*) AS bursts,
       SUM(CASE WHEN fraud_in_burst > 0 THEN 1 ELSE 0 END) AS bursts_with_fraud,
       CAST(AVG(1.0 * burst_size) AS DECIMAL(8,2))           AS avg_burst_size
FROM (
    SELECT card_id, burst_no,
           MAX(burst_size) AS burst_size,
           SUM(is_fraud)   AS fraud_in_burst
    FROM dbo.vw_card_bursts
    GROUP BY card_id, burst_no
) AS per_burst;


-- =====================================================================
-- 08 - Is fraud changing over time? (vw_fraud_trend)
-- =====================================================================

-- Q1: weekly fraud rate and change vs last week (percentage points)
WITH weekly AS (
    SELECT week_number,
           SUM(payments)       AS payments,
           SUM(fraud_payments) AS fraud_payments,
           SUM(fraud_usd)      AS fraud_usd
    FROM dbo.vw_fraud_trend
    GROUP BY week_number
)
SELECT week_number,
       payments,
       fraud_payments,
       CAST(100.0 * fraud_payments / payments AS DECIMAL(6,2)) AS fraud_rate_pct,
       fraud_usd,
       CAST(100.0 * fraud_payments / payments
          - LAG(100.0 * fraud_payments / payments) OVER (ORDER BY week_number)
            AS DECIMAL(6,2))                                   AS change_vs_last_week_pts
FROM weekly
ORDER BY week_number;

-- Q2: fraud by 30-day period (is fraud drifting over the 6 months?)
SELECT (day_number - 1) / 30 + 1 AS period_30d,
       SUM(payments)       AS payments,
       SUM(fraud_payments) AS fraud_payments,
       CAST(100.0 * SUM(fraud_payments) / SUM(payments) AS DECIMAL(6,2)) AS fraud_rate_pct,
       SUM(fraud_usd)      AS fraud_usd
FROM dbo.vw_fraud_trend
GROUP BY (day_number - 1) / 30 + 1
ORDER BY period_30d;
