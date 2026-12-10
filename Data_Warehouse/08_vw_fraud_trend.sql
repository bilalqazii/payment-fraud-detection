-- 08_vw_fraud_trend.sql
-- Daily fraud KPIs with a 7-day moving view (for monitoring and Power BI)

CREATE OR ALTER VIEW dbo.vw_fraud_trend AS
WITH daily AS (                      -- 1. one row per day
    SELECT f.day_number,
           d.week_number,
           COUNT(*)        AS payments,
           SUM(f.is_fraud) AS fraud_payments,
           SUM(CASE WHEN f.is_fraud = 1 THEN f.amount_usd ELSE 0 END) AS fraud_usd
    FROM dbo.fact_payment AS f
    JOIN dbo.dim_day      AS d ON d.day_number = f.day_number
    GROUP BY f.day_number, d.week_number
)
SELECT                               -- 2. daily KPIs + 7-day moving KPIs
    day_number,
    week_number,
    payments,
    fraud_payments,
    CAST(fraud_usd AS DECIMAL(14,2))                       AS fraud_usd,
    CAST(100.0 * fraud_payments / payments AS DECIMAL(6,2)) AS fraud_rate_pct,
    CAST(100.0 * SUM(fraud_payments) OVER (ORDER BY day_number ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
               / SUM(payments)       OVER (ORDER BY day_number ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
         AS DECIMAL(6,2))                                   AS fraud_rate_7d_pct,
    CAST(SUM(fraud_usd) OVER (ORDER BY day_number ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) / 7
         AS DECIMAL(14,2))                                  AS fraud_usd_7d_avg
FROM daily;