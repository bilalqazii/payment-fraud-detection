-- 05_vw_fraud_concentration.sql
-- Is fraud concentrated? Micro-segments ranked by fraud $ per payment, with running totals

CREATE OR ALTER VIEW dbo.vw_fraud_concentration AS
WITH base AS (                       -- 1. each payment with its descriptions
    SELECT f.is_fraud, f.amount_usd,
           p.product_code, c.card_kind, d.device_os, e.email_provider
    FROM dbo.fact_payment AS f
    JOIN dbo.dim_product   AS p ON p.product_key   = f.product_key
    JOIN dbo.dim_card_type AS c ON c.card_type_key = f.card_type_key
    JOIN dbo.dim_device    AS d ON d.device_key    = f.device_key
    JOIN dbo.dim_email     AS e ON e.email_key     = f.purchaser_email_key
),
seg AS (                             -- 2. one row per micro-segment
    SELECT product_code, card_kind, device_os, email_provider,
           COUNT(*)      AS payments,
           SUM(is_fraud) AS fraud_payments,
           SUM(CASE WHEN is_fraud = 1 THEN amount_usd ELSE 0 END) AS fraud_usd
    FROM base
    GROUP BY product_code, card_kind, device_os, email_provider
),
ranked AS (                          -- 3. rank by fraud $ per payment (riskiest first)
    SELECT *,
           ROW_NUMBER() OVER (ORDER BY fraud_usd / payments DESC, payments DESC) AS segment_rank
    FROM seg
)
SELECT                               -- 4. running totals = the concentration curve
    segment_rank,
    product_code, card_kind, device_os, email_provider,
    payments,
    fraud_payments,
    CAST(fraud_usd AS DECIMAL(14,2))            AS fraud_usd,
    CAST(fraud_usd / payments AS DECIMAL(10,2)) AS fraud_usd_per_payment,
    CAST(100.0 * SUM(payments)  OVER (ORDER BY segment_rank ROWS UNBOUNDED PRECEDING)
               / SUM(payments)  OVER () AS DECIMAL(6,2)) AS cum_share_payments_pct,
    CAST(100.0 * SUM(fraud_usd) OVER (ORDER BY segment_rank ROWS UNBOUNDED PRECEDING)
               / SUM(fraud_usd) OVER () AS DECIMAL(6,2)) AS cum_share_fraud_usd_pct
FROM ranked;