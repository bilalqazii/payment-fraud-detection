-- 12_vw_cutoff_simulator.sql
-- Tests every cut-off (0-100) at once: payments scoring at or above the cut-off go to review

CREATE OR ALTER VIEW dbo.vw_cutoff_simulator AS
WITH buckets AS (                     -- 1. one row per whole-number score
    SELECT score_bucket,
           COUNT(*)      AS payments,
           SUM(is_fraud) AS fraud_payments,
           SUM(CASE WHEN is_fraud = 1 THEN amount_usd ELSE 0 END) AS fraud_usd
    FROM dbo.vw_scored_payments
    GROUP BY score_bucket
),
totals AS (                           -- 2. totals for the test months
    SELECT COUNT(*)      AS all_payments,
           SUM(is_fraud) AS all_frauds,
           SUM(CASE WHEN is_fraud = 1 THEN amount_usd ELSE 0 END) AS all_fraud_usd,
           COUNT(DISTINCT day_number) AS days
    FROM dbo.vw_scored_payments
),
flagged AS (                          -- 3. running totals from the highest score down
    SELECT score_bucket AS cutoff,
           SUM(payments)       OVER (ORDER BY score_bucket DESC ROWS UNBOUNDED PRECEDING) AS reviewed,
           SUM(fraud_payments) OVER (ORDER BY score_bucket DESC ROWS UNBOUNDED PRECEDING) AS fraud_caught,
           SUM(fraud_usd)      OVER (ORDER BY score_bucket DESC ROWS UNBOUNDED PRECEDING) AS fraud_usd_caught
    FROM buckets
)
SELECT                                -- 4. fraud-team KPIs and total cost for each cut-off
    f.cutoff,
    f.reviewed,
    CAST(1.0 * f.reviewed / t.days AS DECIMAL(10,1))                                  AS reviews_per_day,
    CAST(100.0 * (t.all_payments - f.reviewed) / t.all_payments AS DECIMAL(6,2))      AS approval_rate_pct,
    CAST(100.0 * f.fraud_usd_caught / t.all_fraud_usd AS DECIMAL(6,2))                AS fraud_usd_caught_pct,
    CAST(100.0 * f.fraud_caught / t.all_frauds AS DECIMAL(6,2))                       AS fraud_caught_pct,
    f.reviewed - f.fraud_caught                                                       AS genuine_stopped,
    CAST(100.0 * (f.reviewed - f.fraud_caught) / (t.all_payments - t.all_frauds) AS DECIMAL(6,2)) AS genuine_stopped_pct,
    CAST(1.0 * (f.reviewed - f.fraud_caught) / NULLIF(f.fraud_caught, 0) AS DECIMAL(8,2)) AS false_positive_ratio,
    CAST(t.all_fraud_usd - f.fraud_usd_caught AS DECIMAL(14,2))                       AS fraud_usd_missed,
    CAST(t.all_fraud_usd - f.fraud_usd_caught
         + f.reviewed * c.review_cost_usd
         + (f.reviewed - f.fraud_caught) * c.friction_cost_usd AS DECIMAL(14,2))      AS total_cost_usd,
    CASE WHEN 1.0 * f.reviewed / t.days <= c.review_capacity_per_day
         THEN 'Yes' ELSE 'No' END                                                     AS within_capacity
FROM flagged AS f
CROSS JOIN totals AS t
CROSS JOIN dbo.cost_assumptions AS c;