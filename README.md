# Journal to Insight: Financial Data Warehouse & Analytics

From general ledger journal entries to three reconciled financial statements and a three-page Power BI dashboard (FY2021–FY2024, EGP).


## Project scope

- **Period:** FY2021–FY2024, amounts in EGP
- **Source:** synthetic data with 19,651 journal entries (44,997 lines)
- **Outputs:** income statement, balance sheet, cash flow statement and a three-page dashboard

## Architecture

![Architecture](images/architecture.jpeg)

CSV sources → staging (`stg`) → star schema (`dwh`) → reporting views (`mart`) → Excel statements and Power BI.

**Tools:** SQL Server (T-SQL), Power Query, Excel, Power BI (DAX)

## Data warehouse design

- **Fact tables:** `fact_gl_entries`, `fact_sales_invoices`, `fact_purchase_invoices`
- **Dimensions:** date, account, customer, product, supplier, department
- **Grain:** one row per journal line (`Entry_ID`, `Line_No`) in the GL fact, and one row per invoice in each subledger fact
- **Reporting layer:** views in the `mart` schema

## Financial reporting logic

- Statements are built from `fact_gl_entries`, not from the invoice subledgers.
- The income statement maps account codes to line items and excludes closing entries.
- The balance sheet uses cumulative balances, with unclosed profit shown as current year earnings.
- Cash flow uses the direct method, classifying cash account lines by `CF_Category`.

## Dashboard

### Executive Summary
![Executive Summary](images/dashboard_executive_summary.png)

### P&L Analytics
![P&L Analytics](images/dashboard_pl.png)

### Cash Flow
![Cash Flow](images/dashboard_cash_flow.png)

## Key insights

### Growth and profitability
| Metric | FY21 | FY22 | FY23 | FY24 |
|---|---|---|---|---|
| Revenue (M) | 102.2 | 119.8 | 152.1 | 161.6 |
| Gross margin | 41.9% | 42.8% | 42.8% | 45.2% |
| EBIT margin | 4.4% | 7.3% | 11.3% | 13.6% |
| Net income (M) | 3.5 | 6.9 | 13.5 | 17.2 |

- **Profit outgrew sales.** Over FY21–FY24, revenue CAGR was 16.5% and net income CAGR was 70.0%.
- **Growth slowed sharply in FY24**, to 6.2% from 27.0% in FY23.
- **FY24 profit growth was helped by margin.** COGS rose 1.7% against 6.2% revenue growth, lifting gross margin by 2.4 points.
- **Salaries are the largest operating expense:** 23.4M in FY24 (46% of OpEx), up 8.3%, faster than revenue.

### Cash and working capital
- **Profit is backed by cash over the period.** Operating cash flow totalled 44.1M against 41.2M of net income (1.07x), although FY22 was weak (0.75x).
- **Cash grew to 31.2M** in FY24, after about 3.2M of investment and 9.2M of financing outflows.
- **FY24 cash bridge:** 25.44M opening + 18.19M operating - 3.20M investing - 9.22M financing = 31.21M closing.
- **Financing outflows are mostly distributions.** Implied dividends = opening retained earnings (33.57M) + net income (17.23M) - closing retained earnings (42.18M) = 8.62M, or 50% of net income. This assumes no other retained earnings adjustments. Debt repayment was a further 0.6M.
- **The cash conversion cycle increased by 11.1 days.** Faster supplier payments added 19.4 days and inventory added 2.4, partly offset by better collection (-10.7).

| Days (year-end balances) | FY23 | FY24 | Effect on CCC |
|---|---|---|---|
| DSO (collection) | 62.2 | 51.5 | -10.7 |
| DIO (inventory) | 33.8 | 36.2 | +2.4 |
| DPO (supplier payment) | 67.2 | 47.8 | +19.4 |
| **CCC = DSO + DIO - DPO** | **28.8** | **39.9** | **+11.1** |

- **Duplicate flags distort receivables.** Open invoices flagged `Duplicate` total 2.94M of 22.79M AR (12.9%). They make up all of the 2.69M net balance over 90 days. Excluding them, overdue above 30 days falls from 2.83M to 0.14M.

### Financial position
- Current ratio rose from 2.96x in FY23 to 3.89x in FY24. The FY24 cash ratio is 1.93x.
- Total liabilities to equity fell from 0.38x in FY23 to 0.26x in FY24.
- Return on average equity was about 27% in FY24.

### Effect of duplicate invoices
All 25 sales invoices flagged as duplicates are still `Disputed` and have ledger entries. Their net amounts are:

| | FY21 | FY22 | FY23 | FY24 |
|---|---|---|---|---|
| Net amount (M) | 0.76 | 0.56 | 0.60 | 0.67 |
| Share of reported revenue | 0.74% | 0.47% | 0.40% | 0.42% |

The ledger confirms they were booked to revenue (2.59M), VAT payable (0.35M) and receivables (2.94M), with no COGS entry. If all are confirmed as duplicates, FY24 revenue growth stays about 6.2%, gross margin is 45.0% against 42.6% in FY23, and pre-tax profit growth moves from 27.3% to about 27.8%. FY24 receivables would fall from 22.79M to 19.85M, and DSO from about 52 to 45 days.

Adjusting both year-end balances and revenue (inventory and payables unchanged):

| Days | FY23 reported | FY23 adjusted | FY24 reported | FY24 adjusted |
|---|---|---|---|---|
| DSO | 62.2 | 57.2 | 51.5 | 45.0 |
| CCC | 28.8 | 23.8 | 39.9 | 33.4 |

The cycle still lengthens after adjustment, by 9.6 days instead of 11.1.

## Recommendations

1. **Investigate duplicate invoices before collecting.** Match each to its original and ledger entry. Reverse confirmed duplicates, including any related cost and tax entries, then restate the statements and ratios.
2. **Review supplier payment timing.** Use agreed credit terms fully, without paying late. One day of payables is about 0.24M (FY24 COGS / 365).
3. **Find the source of the margin gain.** Break it down by product and customer to test whether it is repeatable.
4. **Investigate the revenue slowdown.** Separate price, volume and customer effects.
5. **Tie salary growth to revenue growth**, and track revenue per employee.
6. **Set a cash policy.** With 31.2M in cash and 1.75M of debt, compare reinvestment, debt repayment and dividends.

## Financial statements

### Income statement

![Income statement](images/statement_income.png)

### Balance sheet

![Balance sheet](images/statement_balance_sheet.png)

### Cash flow statement

![Cash flow statement](images/statement_cash_flow.png)

## Data controls

- The general ledger and balance sheet balance to 0.00 EGP.
- Operating, investing and financing cash flows add up to the change in cash in all four years.
- Missing customers on sales records are mapped to an "Unknown Customer" member.
- Flagged invoices are retained and still included in receivables. Open invoice totals, duplicates included, agree to the 22.79M ledger balance.

## Repository structure

| Path | Content |
|---|---|
| `data/` | Source CSV files |
| `sql/` | Staging, star schema and mart scripts |
| `images/` | Architecture, dashboard and statement images |
| `powerbi/journal_to_insight.pbix` | Power BI report |
| `excel/financial_statements.xlsx` | Financial statements workbook |

## How to run

1. On a server with no existing `gl_dw` database, run the scripts in `sql/` in order (01, 02, 03), after updating the CSV paths in the first one.
2. Open `powerbi/journal_to_insight.pbix` and point it to your SQL Server instance.

## Limitations

Synthetic data cannot validate business causes. Reported figures are not adjusted for invoices flagged as duplicates. Headcount and supplier credit terms are not analysed here. DSO, DIO and DPO use year-end balances, so average balances would give different results.