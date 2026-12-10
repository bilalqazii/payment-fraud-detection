-- 07_vw_card_bursts.sql
-- Gaps-and-islands: group each card's payments into bursts
-- (a new burst starts after a gap of more than 1 hour)

CREATE OR ALTER VIEW dbo.vw_card_bursts AS
WITH ordered AS (                    -- 1. time of the card's previous payment
    SELECT payment_id, card_id, seconds_from_start, amount_usd, is_fraud,
           LAG(seconds_from_start) OVER (PARTITION BY card_id
                                         ORDER BY seconds_from_start, payment_id) AS prev_seconds
    FROM dbo.fact_payment
),
flagged AS (                         -- 2. 1 = this payment starts a new burst
    SELECT *,
           CASE WHEN prev_seconds IS NULL
                  OR seconds_from_start - prev_seconds > 3600
                THEN 1 ELSE 0 END AS new_burst
    FROM ordered
),
islands AS (                         -- 3. running count of burst starts = burst number
    SELECT *,
           SUM(new_burst) OVER (PARTITION BY card_id
                                ORDER BY seconds_from_start, payment_id
                                ROWS UNBOUNDED PRECEDING) AS burst_no
    FROM flagged
)
SELECT                               -- 4. size and length of each burst
    payment_id, card_id, burst_no, amount_usd, is_fraud,
    COUNT(*) OVER (PARTITION BY card_id, burst_no) AS burst_size,
    MAX(seconds_from_start) OVER (PARTITION BY card_id, burst_no)
  - MIN(seconds_from_start) OVER (PARTITION BY card_id, burst_no) AS burst_seconds
FROM islands;