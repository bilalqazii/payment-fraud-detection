# Payment Fraud Detection

*Which online card payments should a bank check by hand, and where should it draw the line?*

> **At a cut-off score of 5, the bank catches 64.6% of fraud by value, stops only 5.8% of genuine customers, and needs about 225 reviews per day.**

That sentence is where this project ends up. I started with 590,540 real online card payments, used SQL to find where the fraud hides, trained a model to give every payment a fraud score from 0 to 100, and then worked out where the bank should set its review line to catch the most fraud for the least cost. The data, SQL and model all live in Microsoft Fabric, and the results are in a three-page Power BI dashboard.

## The problem

When someone pays online, the bank has a split second to decide: approve the payment, send it to a person to check, or block it. Every option costs something.

- If it misses a fraud, it loses the money.
- If it stops a genuine customer, that customer is annoyed and might not finish the purchase.
- The fraud team can only check so many payments a day.

So the useful question isn't just "is this payment fraud?". It's "which payments should we check, and how many?"

## The answer in numbers

I tested everything on the last two months of data (days 121 to 182, 175,998 payments). The model never saw these payments while it was learning.

| At cut-off 5 | Result |
|---|---|
| Fraud money caught | 64.6% |
| Fraud cases caught | 66.6% (4,040 of 6,063) |
| Genuine customers stopped | 5.8% (9,902 of 169,935) |
| Payments approved straight away | 92.1% |
| Reviews needed | about 225 a day (13,942 over 62 days) |
| Total cost | $504,666, compared with $950,010 if the bank checked nothing |

Total cost here means the fraud money that gets through, plus $5 for each review, plus $10 for each genuine customer who gets stopped. Those two prices are my own assumptions, so I also tested what happens when they change. With these numbers, cut-off 5 is the cheapest line a team doing 500 reviews a day can manage, and it brings the total cost down by about 47%.

## Dashboard

**Page 1: Fraud overview.** Where fraud is concentrated across devices, products, card types and payment sizes.

![Fraud overview](Dashboards/01_fraud_overview.png)

**Page 2: Model and decision.** How well the model finds fraud, and what cut-off 5 means for the bank.

![Model and decision](Dashboards/02_model_and_decision.png)

**Page 3: Review queue.** What lands on the fraud team's desk each day.

![Review queue](Dashboards/03_review_queue.png)

## What I found

**Where fraud hides (SQL)**

- 3.50% of payments are fraud, which is 3.87% of the money: $3.08M out of $79.74M over 182 days.
- Product W has the lowest fraud rate (2.04%) but two thirds of all fraud money (66.6%). Product C has the highest rate (11.69%) but only 12.7% of the money. Ranking by rate alone would send the team to the wrong place.
- Android devices have the highest fraud rate (13.80%), and credit cards are 2.7 times as risky as debit cards (6.68% against 2.43%).
- Very small payments, $0 to $25, are the riskiest size (6.20%). That looks like criminals testing stolen cards.
- Fraud sticks to cards. When a card's previous payment was fraud, the next one is fraud 38.46% of the time, compared with 2.25% otherwise.
- Even the best mix of SQL segments has to check 70% of payments to catch 80% of the fraud money. That isn't workable, which is why I built a model.

**The model (Python)**

- LightGBM with 104 columns. I trained it on days 1 to 120 and tested it on days 121 to 182. The split is by date and never shuffled, so the model is always predicting the future, the way it would in real life.
- On the test months it scores ROC-AUC 0.904 and PR-AUC 0.521.
- It catches 80% of the fraud money by checking about 17% of payments, roughly four times less work than the SQL segments.
- The scores mean what they say: payments scoring above 50 turn out to be fraud 79% of the time, and those scoring 5 to 10 about 11% of the time.
- Every payment that scores above 2 gets its top three reasons from SHAP, written in plain English so a reviewer can see why it was flagged.

**The decision**

- Where the line should go depends mostly on what it costs to stop a genuine customer. At $2 the best line is 3; at $25 it moves up to 10.
- A bigger team doesn't change it. With 800 reviews a day the best line is still 5. With only 200 a day, it moves to 6.

**The review queue**

- About 225 payments a day go to review (between 140 and 331), so the team never gets close to its limit of 500.
- 4,040 of the 13,942 payments in the queue are real fraud, about 1 in every 3.5 reviews.
- The share of real fraud in the queue slips from about 32% to about 26% over the two test months. The model gets a little worse as fraud changes, so it needs retraining on a regular schedule.

## How I built it

| Step | What I did | Where |
|---|---|---|
| 1. Prepare the data | Joined the payment and device tables, checked duplicates, types and missing values, dropped 12 columns that were more than 90% empty, and added time, amount band and card history features | `Python_Notebooks/01_data_preparation` |
| 2. Model the data | Star schema: `fact_payment` (590,540 rows) and 5 dimension tables, plus 7 data-quality tests that all pass | `Data_Warehouse/01-03` |
| 3. Find the patterns | SQL views for risk by segment, how concentrated fraud is, what happens on a card before fraud (LAG), rapid-fire bursts (gaps and islands) and the trend over time | `Data_Warehouse/04-09` |
| 4. Build features | 17 new features that only look back in time, such as how often this exact card was used in the last hour, day or week | `Python_Notebooks/02_feature_engineering` |
| 5. Train the model | LightGBM with a time-based split, three versions compared in MLflow, the best one registered as `fraud-lgbm` v1 | `Python_Notebooks/03_fraud_model` |
| 6. Score and explain | Scored all 175,998 test payments from 0 to 100, with SHAP reasons for the 29,324 that score above 2 | `Python_Notebooks/04_score_and_explain` |
| 7. Choose the cut-off | Joined the scores to the payments, tested every cut-off from 0 to 100 in one query, and ran what-if scenarios on the costs | `Fraud_Decisioning/10-13` |
| 8. Run the review queue | A queue table, a stored procedure that loads each day's queue riskiest first (with MERGE, so it's safe to run twice), a stored procedure that records a reviewer's decision with their name and the time, and a daily report | `Fraud_Decisioning/14-17` |
| 9. Check the results | The queries behind every number in this README | `Fraud_Decisioning/18_decision_queries.sql` |
| 10. Show it | Power BI dashboard on the star schema, with DAX measures | `Dashboards/` |

## Data

The data comes from the [IEEE-CIS Fraud Detection](https://www.kaggle.com/c/ieee-fraud-detection) competition on Kaggle: real e-commerce card payments from Vesta, a US payment company. I only used the training files, because the test files don't say which payments were fraud. That gives 590,540 payments over 182 days, 20,663 of them fraud, with device and browser details for some of them.

A lot of the columns are masked by the data provider and only have names like C1, D2 or id_31. I left out the 339 masked V columns completely, so the model stays closer to things a person can understand.

The raw data isn't in this repo, as the competition rules ask. Everything here is code, SQL and results.

## Tools

- **Microsoft Fabric:** Lakehouse for the raw and cleaned data, Warehouse for the SQL, Python notebooks (pandas, not PySpark)
- **Python:** pandas, LightGBM, SHAP, and MLflow to track the model versions
- **SQL (T-SQL):** star schema, views, window functions, MERGE, stored procedures
- **Power BI Desktop:** DAX measures, Import mode from the Warehouse

## Repo layout

```
Python_Notebooks/    01 data preparation, 02 features, 03 model, 04 scores and reasons
Data_Warehouse/      01-09: star schema, data-quality tests, fraud pattern views
Fraud_Decisioning/   10-18: cut-off simulator, scenarios, review queue, checking queries
Dashboards/          screenshots of the three Power BI pages
One_Page_Summary.md  the findings and what I'd tell the bank, on one page
```

## How to run it

1. Download `train_transaction.csv` and `train_identity.csv` from the Kaggle competition page (you have to accept its rules first).
2. In Microsoft Fabric, create a Lakehouse called `fraud_lakehouse` and upload both files to `Files/raw`.
3. Run `Python_Notebooks/01_data_preparation`.
4. Create a Warehouse called `fraud_warehouse` and run the `Data_Warehouse` scripts 01 to 09 in order.
5. Run notebooks 02, 03 and 04.
6. Run the `Fraud_Decisioning` scripts 10 to 17 in order. Script 18 has the queries I used to check every result.
7. In Power BI Desktop, go to Home → SQL Server, paste the Warehouse's SQL connection string, choose the `fraud_warehouse` database and pick Import.

I ran it on a small F2 capacity and paused it whenever I wasn't working, to keep the cost down.

## Limits

- The costs ($5 per review, $10 per stopped customer, 500 reviews a day) are my assumptions. Script 13 shows how the best line moves when they change.
- The data has no reviewer decisions, so "real fraud" in the queue comes from the dataset's own labels. I recorded one test decision to check that the procedure works.
- Some of the model's reasons point to masked columns, like "Card-linked count (C1, masked)", which a reviewer can't fully interpret.
- It's one US dataset of online card payments. The amounts are in US dollars, but the method works the same in euros.
- The model slowly loses accuracy, so in a real bank it would need regular retraining and monitoring.

---

Built by Muhammad Bilal.
