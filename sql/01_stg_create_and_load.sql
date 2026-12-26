-- ============================================================================
-- 1. Create Database and Schemas
-- ============================================================================
CREATE DATABASE gl_dw;
GO
USE gl_dw;
GO

CREATE SCHEMA stg;
GO
CREATE SCHEMA dwh;
GO
CREATE SCHEMA mart;
GO

-- ============================================================================
-- 2. Create Staging Tables (matching exact CSV column order)
-- ============================================================================

-- 00_Chart_of_Accounts.csv
CREATE TABLE stg.Chart_of_Accounts (
    Account_Code    INT             NOT NULL,
    Account_Name    VARCHAR(100)   NOT NULL,
    Account_Type    VARCHAR(30)    NOT NULL,
    Normal_Balance  VARCHAR(10)    NOT NULL,
    Statement       VARCHAR(10)    NOT NULL
);

-- 01_Customers_Master.csv
CREATE TABLE stg.Customers_Master (
    Customer_ID         INT             NOT NULL,
    Customer_Name       VARCHAR(100)   NOT NULL,
    Segment             VARCHAR(30)    NOT NULL,
    Industry            VARCHAR(50)    NOT NULL,
    Credit_Limit        DECIMAL(18, 2)  NOT NULL,
    Payment_Terms_Days  INT             NOT NULL,
    Active              INT             NOT NULL,
    Join_Date           DATE            NOT NULL
);

-- 02_Products_Master.csv
CREATE TABLE stg.Products_Master (
    Product_ID          INT             NOT NULL,
    Product_Name        VARCHAR(100)   NOT NULL,
    Category            VARCHAR(50)    NOT NULL,
    Stockable           INT             NOT NULL,
    Base_Cost           DECIMAL(18, 2)  NOT NULL,
    List_Price          DECIMAL(18, 2)  NOT NULL,
    Delivery_Cost_Pct   DECIMAL(10, 4)  NOT NULL,
    Active              INT             NOT NULL,
    Launch_Date         DATE            NOT NULL
);

-- 03_Suppliers_Master.csv
CREATE TABLE stg.Suppliers_Master (
    Supplier_ID         INT             NOT NULL,
    Supplier_Name       VARCHAR(100)   NOT NULL,
    Supplier_Tier       VARCHAR(30)    NOT NULL,
    Country             VARCHAR(50)    NOT NULL,
    Payment_Terms_Days  INT             NOT NULL,
    Avg_Lead_Time_Days  INT             NOT NULL,
    Active              INT             NOT NULL,
    Annual_Spend_Budget DECIMAL(18, 2)  NOT NULL
);

-- 04_Departments_Master.csv
CREATE TABLE stg.Departments_Master (
    Department_ID       INT             NOT NULL,
    Department_Name     VARCHAR(50)    NOT NULL,
    Manager             VARCHAR(100)   NOT NULL,
    Budget_2024         DECIMAL(18, 2)  NOT NULL
);

-- 05_General_Ledger_Journal_Entries.csv
CREATE TABLE stg.General_Ledger (
    Entry_ID        VARCHAR(20)    NOT NULL,
    Line_No         INT             NOT NULL,
    [Date]          DATE            NOT NULL,
    Account_Code    INT             NOT NULL,
    Account_Name    VARCHAR(100)   NOT NULL,
    Debit           DECIMAL(18, 2)  NOT NULL,
    Credit          DECIMAL(18, 2)  NOT NULL,
    Reference_Type  VARCHAR(50)    NOT NULL,
    Reference_ID    VARCHAR(50)    NOT NULL,
    [Description]   VARCHAR(255)   NULL,
    CF_Category     VARCHAR(30)    NULL,
    Customer_ID     FLOAT           NULL,   -- FLOAT because pandas exports nullable ints as 1.0
    Supplier_ID     FLOAT           NULL,
    Department_ID   FLOAT           NULL
);

-- 06_Sales_Invoices_Subledger.csv
CREATE TABLE stg.Sales_Invoices (
    Invoice_Number  VARCHAR(30)    NOT NULL,
    [Date]          DATE            NOT NULL,
    [Type]          VARCHAR(20)    NOT NULL,
    Customer_ID     INT             NULL,
    Product_ID      INT             NULL,
    Department_ID   INT             NOT NULL,
    Quantity        INT             NULL,
    Unit_Price      DECIMAL(18, 2)  NULL,
    [Discount_%]    DECIMAL(6, 2)   NULL,
    Amount          DECIMAL(18, 2)  NOT NULL,
    [VAT_%]         DECIMAL(6, 2)   NULL,
    VAT_Amount      DECIMAL(18, 2)  NOT NULL,
    Total_Amount    DECIMAL(18, 2)  NOT NULL,
    Cost            DECIMAL(18, 2)  NOT NULL,
    Payment_Status  VARCHAR(20)    NOT NULL,
    Payment_Date    DATE            NULL,
    Due_Date        DATE            NOT NULL,
    Data_Flag       VARCHAR(50)    NULL
);

-- 07_Purchase_Invoices_Subledger.csv
CREATE TABLE stg.Purchase_Invoices (
    Invoice_Number  VARCHAR(30)    NOT NULL,
    [Date]          DATE            NOT NULL,
    [Type]          VARCHAR(20)    NOT NULL,
    Supplier_ID     INT             NOT NULL,
    Product_ID      INT             NULL,
    Department_ID   INT             NOT NULL,
    Quantity        INT             NULL,
    Unit_Price      DECIMAL(18, 2)  NULL,
    [Discount_%]    DECIMAL(6, 2)   NULL,
    Amount          DECIMAL(18, 2)  NOT NULL,
    [VAT_%]         DECIMAL(6, 2)   NULL,
    VAT_Amount      DECIMAL(18, 2)  NOT NULL,
    Total_Amount    DECIMAL(18, 2)  NOT NULL,
    Payment_Status  VARCHAR(20)    NOT NULL,
    Payment_Date    DATE            NULL,
    Due_Date        DATE            NOT NULL,
    Data_Flag       VARCHAR(50)    NULL
);
GO
-- ============================================================================
-- 3. Bulk Load CSVs (update the folder path to match your machine)
-- ============================================================================
BULK INSERT stg.Chart_of_Accounts
FROM 'D:\01_Projects\journal-to-insight\data\00_Chart_of_Accounts.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.Customers_Master
FROM 'D:\01_Projects\journal-to-insight\data\01_Customers_Master.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.Products_Master
FROM 'D:\01_Projects\journal-to-insight\data\02_Products_Master.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.Suppliers_Master
FROM 'D:\01_Projects\journal-to-insight\data\03_Suppliers_Master.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.Departments_Master
FROM 'D:\01_Projects\journal-to-insight\data\04_Departments_Master.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.General_Ledger
FROM 'D:\01_Projects\journal-to-insight\data\05_General_Ledger_Journal_Entries.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.Sales_Invoices
FROM 'D:\01_Projects\journal-to-insight\data\06_Sales_Invoices_Subledger.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');

BULK INSERT stg.Purchase_Invoices
FROM 'D:\01_Projects\journal-to-insight\data\07_Purchase_Invoices_Subledger.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a');
GO

-- ============================================================================
-- 4. Post-Load Sanity Check
-- ============================================================================
SELECT 
    COUNT(*) AS Total_Lines,
    SUM(Debit) AS Total_Debit,
    SUM(Credit) AS Total_Credit,
    SUM(Debit) - SUM(Credit) AS Diff
FROM stg.General_Ledger;