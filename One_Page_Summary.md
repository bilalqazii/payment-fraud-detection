# One-page summary: catching card fraud without stopping good customers

**Data:** 590,540 real online card payments over 182 days, from Vesta (IEEE-CIS on Kaggle). All results below come from the last 62 days (175,998 payments), which the model never saw while it was learning.

## The question

Which payments should the fraud team check by hand, and where should the bank draw the line so it catches the most fraud for the least cost, without giving the team more work than it can handle?

## The answer

Send every payment that scores 5 or more (out of 100) to review, and approve the rest.

At that line the bank:

- catches 64.6% of the fraud money, and two thirds of the fraud cases
- stops only 5.8% of genuine customers
- approves 92% of payments straight away
- needs about 225 reviews a day, well under a team limit of 500
- spends $504,666 in total instead of $950,010 by checking nothing, about 47% less

Total cost is the fraud money that gets through, plus $5 for each review, plus $10 for each genuine customer who gets stopped. The $5 and $10 are my assumptions.

## Why it works

- **Fraud is concentrated.** The model finds 80% of the fraud money by checking about 17% of payments. The best mix of SQL segments needed 70% for the same result.
- **The score can be trusted.** Payments scoring above 50 are real fraud 79% of the time. Between 5 and 10, it's about 11%.
- **Rates can mislead.** Product W has the lowest fraud rate (2.04%) but 66.6% of all the fraud money. Money matters more than rate when deciding where to look.

## What I'd recommend

1. **Set the review line at 5.** Everything below it goes through without a check.
2. **Work the queue from the top.** The highest scores are mostly fraud, so the team finds the most money first.
3. **Watch the hit rate every week.** This is the share of reviewed payments that turn out to be fraud. It slipped from about 32% to about 26% in two months, so the model should be retrained on a regular schedule, for example monthly.
4. **Re-check the line when costs change.** If stopping a genuine customer costs $25 instead of $10, the best line moves up to 10. At $2 it moves down to 3. Hiring more reviewers doesn't change it: even with 800 reviews a day, 5 is still the best line.

## Things to keep in mind

- The costs are assumptions. The answer moves with them, which is why I tested five scenarios.
- Some of the model's reasons point to masked columns, so a reviewer can't always see exactly why a score is high.
- These results come from one US dataset. A bank would need to run the same steps on its own payments before using the line.

*Muhammad Bilal*
