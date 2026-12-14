-- 14_create_review_queue.sql
-- The fraud team's work list: one row per payment sent for review, with its decision

DROP TABLE IF EXISTS dbo.review_queue;
CREATE TABLE dbo.review_queue (
    queue_id     BIGINT IDENTITY,     -- automatic ID for each queue row
    payment_id   BIGINT,
    day_number   INT,
    fraud_score  DECIMAL(5,1),
    queue_rank   INT,                 -- 1 = the riskiest payment of that day
    amount_usd   DECIMAL(14,2),
    reason_1     VARCHAR(100),
    reason_2     VARCHAR(100),
    reason_3     VARCHAR(100),
    status       VARCHAR(20),         -- 'Pending', then 'Fraud' or 'Genuine'
    reviewer     VARCHAR(50),
    loaded_at    DATETIME2(6),        -- audit: when the payment entered the queue
    decided_at   DATETIME2(6)         -- audit: when the reviewer decided
);

SELECT * FROM dbo.review_queue;       -- empty for now