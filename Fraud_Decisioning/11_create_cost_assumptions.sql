-- 11_create_cost_assumptions.sql
-- The business assumptions behind the cut-off decision (illustrations: change them to test "what if")

DROP TABLE IF EXISTS dbo.cost_assumptions;
CREATE TABLE dbo.cost_assumptions (
    review_cost_usd         DECIMAL(10,2),   -- cost of one manual review (about 3 minutes of a reviewer's time)
    friction_cost_usd       DECIMAL(10,2),   -- cost of stopping a genuine customer (delay; some give up)
    review_capacity_per_day INT              -- reviews the team can do per day (e.g. 5 reviewers x 100)
);
INSERT INTO dbo.cost_assumptions VALUES (5.00, 10.00, 500);

SELECT * FROM dbo.cost_assumptions;