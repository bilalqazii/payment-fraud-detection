-- 13_vw_cutoff_scenarios.sql
-- The best cut-off under different business assumptions (team size and cost of stopping a customer)

CREATE OR ALTER VIEW dbo.vw_cutoff_scenarios AS
WITH scenarios AS (                   -- 1. the "what if" cases to compare
    SELECT '1. Base case'           AS scenario, 5.00 AS review_cost_usd, 10.00 AS friction_cost_usd, 500 AS capacity_per_day
    UNION ALL SELECT '2. Low friction ($2)',     5.00,  2.00, 500
    UNION ALL SELECT '3. High friction ($25)',   5.00, 25.00, 500
    UNION ALL SELECT '4. Small team (200/day)',  5.00, 10.00, 200
    UNION ALL SELECT '5. Big team (800/day)',    5.00, 10.00, 800
),
costed AS (                           -- 2. total cost of every cut-off under every scenario
    SELECT s.scenario, v.cutoff, v.reviews_per_day, v.approval_rate_pct,
           v.fraud_usd_caught_pct, v.genuine_stopped_pct,
           v.fraud_usd_missed + v.reviewed * s.review_cost_usd
                              + v.genuine_stopped * s.friction_cost_usd AS total_cost_usd
    FROM dbo.vw_cutoff_simulator AS v
    CROSS JOIN scenarios AS s
    WHERE v.reviews_per_day <= s.capacity_per_day      -- only cut-offs the team can handle
),
ranked AS (                           -- 3. cheapest cut-off first, within each scenario
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY scenario ORDER BY total_cost_usd) AS cost_rank
    FROM costed
)
SELECT scenario, cutoff, reviews_per_day, approval_rate_pct, fraud_usd_caught_pct,
       genuine_stopped_pct, CAST(total_cost_usd AS DECIMAL(14,2)) AS total_cost_usd
FROM ranked
WHERE cost_rank = 1;