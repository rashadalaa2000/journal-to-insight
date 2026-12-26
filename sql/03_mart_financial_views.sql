USE gl_dw;
GO

-- ============================================================================
-- 1. Quarterly Pre-Closing Trial Balance (matches 08_Trial_Balance)
-- ============================================================================
CREATE OR ALTER VIEW mart.vw_trial_balance_quarterly AS
WITH Quarters AS (
    SELECT 
        Year_Quarter AS [Quarter],
        MAX(Date_Key) AS Quarter_End
    FROM dwh.dim_date
    WHERE [Year] BETWEEN 2021 AND 2024
    GROUP BY Year_Quarter
)
SELECT
    q.[Quarter],
    q.Quarter_End,
    a.Account_Code,
    a.Account_Name,
    a.Account_Type,
    a.Normal_Balance,
    CAST(ISNULL(SUM(
        CASE 
            WHEN a.Normal_Balance = 'Debit' THEN gl.Debit - gl.Credit
            ELSE gl.Credit - gl.Debit
        END
    ), 0) AS DECIMAL(18, 2)) AS Balance
FROM Quarters q
CROSS JOIN dwh.dim_account a
LEFT JOIN dwh.fact_gl_entries gl
    ON gl.Account_Code = a.Account_Code
    AND gl.Date_Key <= q.Quarter_End
    -- Pre-closing: exclude only the current year's closing entry
    AND NOT (gl.Reference_Type = 'Closing' AND YEAR(gl.Date_Key) = YEAR(q.Quarter_End))
GROUP BY q.[Quarter], q.Quarter_End, a.Account_Code, a.Account_Name, a.Account_Type, a.Normal_Balance;
GO

-- ============================================================================
-- 2. Monthly Income Statement (matches 09_ANSWER_KEY_Income_Statement)
-- ============================================================================
CREATE OR ALTER VIEW mart.vw_income_statement_monthly AS
WITH MonthlyBase AS (
    SELECT
        DATEFROMPARTS(d.[Year], d.[Month], 1) AS [Date],
        d.[Year],
        d.[Month],
        d.Month_Name,
        SUM(CASE WHEN gl.Account_Code = 4000 THEN gl.Credit - gl.Debit ELSE 0 END) AS Revenue,
        SUM(CASE WHEN gl.Account_Code = 5000 THEN gl.Debit - gl.Credit ELSE 0 END) AS COGS,
        SUM(CASE WHEN gl.Account_Code = 5100 THEN gl.Debit - gl.Credit ELSE 0 END) AS Salaries,
        SUM(CASE WHEN gl.Account_Code = 5200 THEN gl.Debit - gl.Credit ELSE 0 END) AS Rent,
        SUM(CASE WHEN gl.Account_Code = 5300 THEN gl.Debit - gl.Credit ELSE 0 END) AS Utilities,
        SUM(CASE WHEN gl.Account_Code = 5400 THEN gl.Debit - gl.Credit ELSE 0 END) AS Marketing,
        SUM(CASE WHEN gl.Account_Code = 5500 THEN gl.Debit - gl.Credit ELSE 0 END) AS Depreciation,
        SUM(CASE WHEN gl.Account_Code = 5600 THEN gl.Debit - gl.Credit ELSE 0 END) AS Maintenance,
        SUM(CASE WHEN gl.Account_Code = 5700 THEN gl.Debit - gl.Credit ELSE 0 END) AS Other_OpEx,
        SUM(CASE WHEN gl.Account_Code = 5800 THEN gl.Debit - gl.Credit ELSE 0 END) AS Interest_Expense,
        SUM(CASE WHEN gl.Account_Code = 6000 THEN gl.Credit - gl.Debit ELSE 0 END) AS Other_Income,
        SUM(CASE WHEN gl.Account_Code = 5900 THEN gl.Debit - gl.Credit ELSE 0 END) AS Tax
    FROM dwh.dim_date d
    LEFT JOIN dwh.fact_gl_entries gl
        ON gl.Date_Key = d.Date_Key
        AND gl.Reference_Type <> 'Closing'
    WHERE d.[Year] BETWEEN 2021 AND 2024
    GROUP BY d.[Year], d.[Month], d.Month_Name
)
SELECT
    [Date],
    [Year],
    [Month],
    Month_Name,
    Revenue,
    COGS,
    Revenue - COGS AS Gross_Profit,
    CAST(CASE WHEN Revenue <> 0 THEN (Revenue - COGS) * 100.0 / Revenue ELSE 0 END AS DECIMAL(10, 2)) AS Gross_Margin_Pct,
    Salaries,
    Rent,
    Utilities,
    Marketing,
    Depreciation,
    Maintenance,
    Other_OpEx,
    (Salaries + Rent + Utilities + Marketing + Depreciation + Maintenance + Other_OpEx) AS Total_OpEx,
    (Revenue - COGS) - (Salaries + Rent + Utilities + Marketing + Depreciation + Maintenance + Other_OpEx) AS EBIT,
    CAST(CASE WHEN Revenue <> 0 THEN ((Revenue - COGS) - (Salaries + Rent + Utilities + Marketing + Depreciation + Maintenance + Other_OpEx)) * 100.0 / Revenue ELSE 0 END AS DECIMAL(10, 2)) AS Operating_Margin_Pct,
    Interest_Expense,
    Other_Income,
    (Revenue - COGS) - (Salaries + Rent + Utilities + Marketing + Depreciation + Maintenance + Other_OpEx) - Interest_Expense + Other_Income AS EBT,
    Tax,
    (Revenue - COGS) - (Salaries + Rent + Utilities + Marketing + Depreciation + Maintenance + Other_OpEx) - Interest_Expense + Other_Income - Tax AS Net_Income,
    CAST(CASE WHEN Revenue <> 0 THEN ((Revenue - COGS) - (Salaries + Rent + Utilities + Marketing + Depreciation + Maintenance + Other_OpEx) - Interest_Expense + Other_Income - Tax) * 100.0 / Revenue ELSE 0 END AS DECIMAL(10, 2)) AS Net_Margin_Pct
FROM MonthlyBase;
GO

-- ============================================================================
-- 3. Quarterly Balance Sheet (matches 10_ANSWER_KEY_Balance_Sheet)
-- ============================================================================
CREATE OR ALTER VIEW mart.vw_balance_sheet_quarterly AS
WITH Quarters AS (
    SELECT 
        Year_Quarter AS [Quarter],
        MAX(Date_Key) AS Quarter_End
    FROM dwh.dim_date
    WHERE [Year] BETWEEN 2021 AND 2024
    GROUP BY Year_Quarter
),
Balances AS (
    SELECT
        q.[Quarter],
        q.Quarter_End AS [Date],
        SUM(CASE WHEN gl.Account_Code = 1000 THEN gl.Debit - gl.Credit ELSE 0 END) AS Cash,
        SUM(CASE WHEN gl.Account_Code = 1100 THEN gl.Debit - gl.Credit ELSE 0 END) AS Accounts_Receivable,
        SUM(CASE WHEN gl.Account_Code = 1150 THEN gl.Debit - gl.Credit ELSE 0 END) AS VAT_Receivable,
        SUM(CASE WHEN gl.Account_Code = 1200 THEN gl.Debit - gl.Credit ELSE 0 END) AS Inventory,
        SUM(CASE WHEN gl.Account_Code = 1300 THEN gl.Debit - gl.Credit ELSE 0 END) AS Prepaid_Expenses,
        SUM(CASE WHEN gl.Account_Code = 1400 THEN gl.Debit - gl.Credit ELSE 0 END)
          - SUM(CASE WHEN gl.Account_Code = 1450 THEN gl.Credit - gl.Debit ELSE 0 END) AS PPE_Net,
        SUM(CASE WHEN gl.Account_Code = 1500 THEN gl.Debit - gl.Credit ELSE 0 END) AS Intangible_Assets,
        SUM(CASE WHEN gl.Account_Code = 1600 THEN gl.Debit - gl.Credit ELSE 0 END) AS Goodwill,
        SUM(CASE WHEN gl.Account_Code = 1700 THEN gl.Debit - gl.Credit ELSE 0 END) AS Long_Term_Receivables,
        SUM(CASE WHEN gl.Account_Code = 2000 THEN gl.Credit - gl.Debit ELSE 0 END) AS Accounts_Payable,
        SUM(CASE WHEN gl.Account_Code = 2100 THEN gl.Credit - gl.Debit ELSE 0 END) AS Accrued_Payroll,
        SUM(CASE WHEN gl.Account_Code = 2150 THEN gl.Credit - gl.Debit ELSE 0 END) AS Accrued_Expenses,
        SUM(CASE WHEN gl.Account_Code = 2200 THEN gl.Credit - gl.Debit ELSE 0 END) AS Current_Tax_Payable,
        SUM(CASE WHEN gl.Account_Code = 2250 THEN gl.Credit - gl.Debit ELSE 0 END) AS VAT_Payable,
        SUM(CASE WHEN gl.Account_Code = 2300 THEN gl.Credit - gl.Debit ELSE 0 END) AS Short_Term_Debt,
        SUM(CASE WHEN gl.Account_Code = 2400 THEN gl.Credit - gl.Debit ELSE 0 END) AS Long_Term_Debt,
        SUM(CASE WHEN gl.Account_Code = 2500 THEN gl.Credit - gl.Debit ELSE 0 END) AS Deferred_Tax_Liability,
        SUM(CASE WHEN gl.Account_Code = 3000 THEN gl.Credit - gl.Debit ELSE 0 END) AS Share_Capital,
        SUM(CASE WHEN gl.Account_Code = 3100 THEN gl.Credit - gl.Debit ELSE 0 END) AS Retained_Earnings,
        -- Unclosed YTD net income sits in IS accounts until annual Dec-31 closing
        SUM(CASE WHEN a.Account_Type IN ('Revenue', 'Expense') THEN gl.Credit - gl.Debit ELSE 0 END) AS Current_Year_Earnings
    FROM Quarters q
    JOIN dwh.fact_gl_entries gl ON gl.Date_Key <= q.Quarter_End
    JOIN dwh.dim_account a ON a.Account_Code = gl.Account_Code
    GROUP BY q.[Quarter], q.Quarter_End
)
SELECT
    [Quarter],
    [Date],
    Cash, Accounts_Receivable, VAT_Receivable, Inventory, Prepaid_Expenses,
    (Cash + Accounts_Receivable + VAT_Receivable + Inventory + Prepaid_Expenses) AS Current_Assets,
    PPE_Net, Intangible_Assets, Goodwill, Long_Term_Receivables,
    (PPE_Net + Intangible_Assets + Goodwill + Long_Term_Receivables) AS Non_Current_Assets,
    (Cash + Accounts_Receivable + VAT_Receivable + Inventory + Prepaid_Expenses + PPE_Net + Intangible_Assets + Goodwill + Long_Term_Receivables) AS Total_Assets,
    Accounts_Payable, Accrued_Payroll, Accrued_Expenses, Current_Tax_Payable, VAT_Payable, Short_Term_Debt,
    (Accounts_Payable + Accrued_Payroll + Accrued_Expenses + Current_Tax_Payable + VAT_Payable + Short_Term_Debt) AS Current_Liabilities,
    Long_Term_Debt, Deferred_Tax_Liability,
    (Long_Term_Debt + Deferred_Tax_Liability) AS Non_Current_Liabilities,
    (Accounts_Payable + Accrued_Payroll + Accrued_Expenses + Current_Tax_Payable + VAT_Payable + Short_Term_Debt + Long_Term_Debt + Deferred_Tax_Liability) AS Total_Liabilities,
    Share_Capital, Retained_Earnings, Current_Year_Earnings,
    (Share_Capital + Retained_Earnings + Current_Year_Earnings) AS Total_Equity,
    (Cash + Accounts_Receivable + VAT_Receivable + Inventory + Prepaid_Expenses + PPE_Net + Intangible_Assets + Goodwill + Long_Term_Receivables)
      - (Accounts_Payable + Accrued_Payroll + Accrued_Expenses + Current_Tax_Payable + VAT_Payable + Short_Term_Debt + Long_Term_Debt + Deferred_Tax_Liability)
      - (Share_Capital + Retained_Earnings + Current_Year_Earnings) AS Check_Balance
FROM Balances;
GO

-- ============================================================================
-- 4. Quarterly Cash Flow Statement (matches 11_ANSWER_KEY_Cash_Flow)
-- ============================================================================
CREATE OR ALTER VIEW mart.vw_cash_flow_quarterly AS
WITH Quarters AS (
    SELECT 
        Year_Quarter AS [Quarter],
        MIN(Date_Key) AS Quarter_Start,
        MAX(Date_Key) AS Quarter_End
    FROM dwh.dim_date
    WHERE [Year] BETWEEN 2021 AND 2024
    GROUP BY Year_Quarter
)
SELECT
    q.[Quarter],
    q.Quarter_End,
    SUM(CASE WHEN gl.Date_Key >= q.Quarter_Start AND gl.CF_Category = 'Operating' THEN gl.Debit - gl.Credit ELSE 0 END) AS Cash_from_Operations,
    SUM(CASE WHEN gl.Date_Key >= q.Quarter_Start AND gl.CF_Category = 'Investing' THEN gl.Debit - gl.Credit ELSE 0 END) AS Cash_from_Investing,
    SUM(CASE WHEN gl.Date_Key >= q.Quarter_Start AND gl.CF_Category = 'Financing' THEN gl.Debit - gl.Credit ELSE 0 END) AS Cash_from_Financing,
    SUM(CASE WHEN gl.Date_Key >= q.Quarter_Start AND gl.Reference_Type <> 'Opening' THEN gl.Debit - gl.Credit ELSE 0 END) AS Net_Change_in_Cash,
    SUM(CASE WHEN gl.Date_Key < q.Quarter_Start THEN gl.Debit - gl.Credit ELSE 0 END) AS Opening_Cash,
    SUM(gl.Debit - gl.Credit) AS Closing_Cash
FROM Quarters q
JOIN dwh.fact_gl_entries gl
    ON gl.Account_Code = 1000
    AND gl.Date_Key <= q.Quarter_End
GROUP BY q.[Quarter], q.Quarter_End;
GO

-- ============================================================================
-- 5. AR & AP Aging View (as of dataset end 2024-12-31)
-- ============================================================================
CREATE OR ALTER VIEW mart.vw_ar_ap_aging AS
SELECT
    'AR' AS Ledger_Type,
    s.Invoice_Number,
    s.Date_Key AS Invoice_Date,
    s.Due_Date,
    s.Customer_ID AS Partner_ID,
    c.Customer_Name AS Partner_Name,
    c.Segment AS Partner_Tier,
    s.Total_Amount AS Open_Amount,
    s.Payment_Status,
    s.Data_Flag,
    DATEDIFF(DAY, s.Due_Date, '2024-12-31') AS Days_Past_Due,
    CASE
        WHEN DATEDIFF(DAY, s.Due_Date, '2024-12-31') <= 0 THEN 'Current'
        WHEN DATEDIFF(DAY, s.Due_Date, '2024-12-31') <= 30 THEN '1-30 Days'
        WHEN DATEDIFF(DAY, s.Due_Date, '2024-12-31') <= 60 THEN '31-60 Days'
        WHEN DATEDIFF(DAY, s.Due_Date, '2024-12-31') <= 90 THEN '61-90 Days'
        ELSE '90+ Days'
    END AS Aging_Bucket
FROM dwh.fact_sales_invoices s
JOIN dwh.dim_customer c ON c.Customer_ID = s.Customer_ID
WHERE s.Payment_Status <> 'Paid'

UNION ALL

SELECT
    'AP' AS Ledger_Type,
    p.Invoice_Number,
    p.Date_Key AS Invoice_Date,
    p.Due_Date,
    p.Supplier_ID AS Partner_ID,
    sup.Supplier_Name AS Partner_Name,
    sup.Supplier_Tier AS Partner_Tier,
    p.Total_Amount AS Open_Amount,
    p.Payment_Status,
    p.Data_Flag,
    DATEDIFF(DAY, p.Due_Date, '2024-12-31') AS Days_Past_Due,
    CASE
        WHEN DATEDIFF(DAY, p.Due_Date, '2024-12-31') <= 0 THEN 'Current'
        WHEN DATEDIFF(DAY, p.Due_Date, '2024-12-31') <= 30 THEN '1-30 Days'
        WHEN DATEDIFF(DAY, p.Due_Date, '2024-12-31') <= 60 THEN '31-60 Days'
        WHEN DATEDIFF(DAY, p.Due_Date, '2024-12-31') <= 90 THEN '61-90 Days'
        ELSE '90+ Days'
    END AS Aging_Bucket
FROM dwh.fact_purchase_invoices p
JOIN dwh.dim_supplier sup ON sup.Supplier_ID = p.Supplier_ID
WHERE p.Payment_Status <> 'Paid';
GO

-- ============================================================================
-- 6. Data Quality Audit View (for Power BI Data Quality Page)
-- ============================================================================
CREATE OR ALTER VIEW mart.vw_data_quality_audit AS
SELECT
    'Sales' AS Subledger,
    Data_Flag,
    CASE WHEN VAT_Pct IS NULL AND Data_Flag <> 'Opening_Balance' THEN 1 ELSE 0 END AS Missing_VAT_Flag,
    COUNT(*) AS Invoice_Count,
    SUM(Amount) AS Total_Net_Amount,
    SUM(VAT_Amount) AS Total_VAT,
    SUM(Total_Amount) AS Total_Gross_Amount,
    SUM(Cost) AS Total_Cost
FROM dwh.fact_sales_invoices
WHERE Data_Flag <> 'Clean' OR (VAT_Pct IS NULL AND Data_Flag <> 'Opening_Balance')
GROUP BY Data_Flag, CASE WHEN VAT_Pct IS NULL AND Data_Flag <> 'Opening_Balance' THEN 1 ELSE 0 END

UNION ALL

SELECT
    'Purchase' AS Subledger,
    Data_Flag,
    CASE WHEN VAT_Pct IS NULL AND Data_Flag <> 'Opening_Balance' THEN 1 ELSE 0 END AS Missing_VAT_Flag,
    COUNT(*) AS Invoice_Count,
    SUM(Amount) AS Total_Net_Amount,
    SUM(VAT_Amount) AS Total_VAT,
    SUM(Total_Amount) AS Total_Gross_Amount,
    0.00 AS Total_Cost
FROM dwh.fact_purchase_invoices
WHERE Data_Flag <> 'Clean' OR (VAT_Pct IS NULL AND Data_Flag <> 'Opening_Balance')
GROUP BY Data_Flag, CASE WHEN VAT_Pct IS NULL AND Data_Flag <> 'Opening_Balance' THEN 1 ELSE 0 END;
GO

-- ============================================================================
-- 7. Quick Reconciliation Check
-- ============================================================================
SELECT 
    bs.[Quarter],
    bs.Check_Balance AS BS_Imbalance,
    bs.Cash AS BS_Cash,
    cf.Closing_Cash AS CF_Cash,
    bs.Cash - cf.Closing_Cash AS Cash_Diff
FROM mart.vw_balance_sheet_quarterly bs
JOIN mart.vw_cash_flow_quarterly cf ON cf.[Quarter] = bs.[Quarter]
ORDER BY bs.[Quarter];