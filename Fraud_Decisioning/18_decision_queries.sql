-- 18_decision_queries.sql
-- The queries behind every result in the decisioning layer (scripts 10-17).
-- Run in fraud_warehouse after scripts 10-17, one block at a time: select it, then Run.
-- Blocks marked (changes data) are safe to run again: MERGE adds no duplicates,
-- and a payment that already has a decision is never changed.


-- =====================================================================
-- 10 - Did every test payment get its score? (vw_scored_payments)
-- =====================================================================

-- Q1: payments, frauds, fraud $ and days covered
-- Result: 175,998 payments, 6,063 frauds, $950,009.79 of fraud, days 121-182
SELECT COUNT(*)      AS scored_payments,
       SUM(is_fraud) AS fraud_payments,
       CAST(SUM(CASE WHEN is_fraud = 1 THEN amount_usd ELSE 0 END) AS DECIMAL(14,2)) AS fraud_usd,
       MIN(day_number) AS first_day,
       MAX(day_number) AS last_day
FROM dbo.vw_scored_payments;


-- =====================================================================
-- 12 - Where should the cut-off be? (vw_cutoff_simulator)
-- =====================================================================

-- Q1: the cheapest cut-off the review team can handle
-- Result: cut-off 5, 224.9 reviews a day, 64.64% of fraud $ caught, total cost $504,665.58
SELECT TOP 1 *
FROM dbo.vw_cutoff_simulator
WHERE within_capacity = 'Yes'
ORDER BY total_cost_usd;

-- Q2: the trade-off at a few cut-offs (a lower cut-off catches more fraud
--     but stops more genuine customers and needs more reviews)
SELECT cutoff, reviews_per_day, approval_rate_pct, fraud_usd_caught_pct,
       genuine_stopped_pct, false_positive_ratio, total_cost_usd, within_capacity
FROM dbo.vw_cutoff_simulator
WHERE cutoff IN (1, 2, 3, 5, 8, 10, 15, 20, 30, 50)
ORDER BY cutoff;


-- =====================================================================
-- 13 - Does the best cut-off change with the assumptions? (vw_cutoff_scenarios)
-- =====================================================================

-- Q1: the best cut-off in each what-if scenario
-- Result: friction $2 -> 3, $10 -> 5, $25 -> 10; team of 200/day -> 6, 800/day -> 5
SELECT * FROM dbo.vw_cutoff_scenarios ORDER BY scenario;


-- =====================================================================
-- 15-16 - Does the review queue work? (usp_load_review_queue, usp_record_decision)
-- =====================================================================

-- Q1 (changes data): load one day's queue
-- Result: day 150 = 201 payments; loading the day again still gives 201
EXEC dbo.usp_load_review_queue @day_number = 150;

-- Q2: the top 10 of that day's queue, riskiest first, with the reasons a reviewer sees
SELECT TOP 10 queue_rank, fraud_score, amount_usd, reason_1, reason_2, reason_3, status
FROM dbo.review_queue
WHERE day_number = 150
ORDER BY queue_rank;

-- Q3 (changes data): test a decision on day 150's riskiest payment
-- Result: payment 3484632 marked Fraud by reviewer bilal, with the time
DECLARE @pid BIGINT = (SELECT payment_id FROM dbo.review_queue WHERE day_number = 150 AND queue_rank = 1);
EXEC dbo.usp_record_decision @payment_id = @pid, @decision = 'Fraud', @reviewer = 'bilal';

-- Q4 (changes data): load the queue for every test day (121-182)
DECLARE @d INT = 121;
WHILE @d <= 182
BEGIN
    EXEC dbo.usp_load_review_queue @day_number = @d;
    SET @d = @d + 1;
END;

-- Q5: total queued and decisions recorded
-- Result: 13,942 queued (the same as the simulator at cut-off 5), 1 decided as Fraud
SELECT COUNT(*) AS total_queued, SUM(CASE WHEN status = 'Fraud' THEN 1 ELSE 0 END) AS decided_fraud
FROM dbo.review_queue;


-- =====================================================================
-- 17 - How does the queue look each day? (vw_review_queue_report)
-- =====================================================================

-- Q1: one row per day: queue size, decisions, money and real fraud in the queue
-- Result: 62 days; 4,040 real frauds among 13,942 queued (28.98% hit rate)
SELECT * FROM dbo.vw_review_queue_report ORDER BY day_number;
