-- 06_vw_card_journey.sql
-- Each payment compared with the SAME card's previous payment

CREATE OR ALTER VIEW dbo.vw_card_journey AS
WITH j AS (
    SELECT
        payment_id, card_id, seconds_from_start, amount_usd, is_fraud,
        LAG(seconds_from_start) OVER (PARTITION BY card_id ORDER BY seconds_from_start, payment_id) AS prev_seconds,
        LAG(amount_usd)         OVER (PARTITION BY card_id ORDER BY seconds_from_start, payment_id) AS prev_amount_usd,
        LAG(is_fraud)           OVER (PARTITION BY card_id ORDER BY seconds_from_start, payment_id) AS prev_is_fraud
    FROM dbo.fact_payment
)
SELECT
    payment_id, card_id, amount_usd, is_fraud, prev_is_fraud,
    (seconds_from_start - prev_seconds) / 60.0 AS minutes_since_prev,
    amount_usd / NULLIF(prev_amount_usd, 0)    AS amount_vs_prev,
    CASE
        WHEN prev_seconds IS NULL                       THEN '0. First payment on card'
        WHEN seconds_from_start - prev_seconds < 60     THEN '1. Under 1 minute'
        WHEN seconds_from_start - prev_seconds < 600    THEN '2. 1-10 minutes'
        WHEN seconds_from_start - prev_seconds < 3600   THEN '3. 10-60 minutes'
        WHEN seconds_from_start - prev_seconds < 86400  THEN '4. 1-24 hours'
        WHEN seconds_from_start - prev_seconds < 604800 THEN '5. 1-7 days'
        ELSE '6. Over 7 days'
    END AS gap_band
FROM j;