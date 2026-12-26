USE gl_dw;
GO

-- ============================================================================
-- 1. Build Dimensions
-- ============================================================================

-- 1.1 dim_date (covers 2020-01-01 to 2025-12-31 for opening docs & due dates)
CREATE TABLE dwh.dim_date (
    Date_Key        DATE            NOT NULL PRIMARY KEY,
    [Year]          INT             NOT NULL,
    [Quarter]       INT             NOT NULL,
    Year_Quarter    VARCHAR(7)      NOT NULL,   -- e.g. '2021-Q1'
    [Month]         INT             NOT NULL,
    Month_Name      VARCHAR(15)     NOT NULL,
    [Day]           INT             NOT NULL,
    Day_Name        VARCHAR(15)     NOT NULL,
    Is_Weekend      BIT             NOT NULL    -- Egypt weekend: Friday & Saturday
);

WITH DateSeq AS (
    SELECT CAST('2020-01-01' AS DATE) AS dt
    UNION ALL
    SELECT DATEADD(DAY, 1, dt)
    FROM DateSeq
    WHERE dt < '2025-12-31'
)
INSERT INTO dwh.dim_date
SELECT
    dt AS Date_Key,
    YEAR(dt) AS [Year],
    DATEPART(QUARTER, dt) AS [Quarter],
    CONCAT(YEAR(dt), '-Q', DATEPART(QUARTER, dt)) AS Year_Quarter,
    MONTH(dt) AS [Month],
    DATENAME(MONTH, dt) AS Month_Name,
    DAY(dt) AS [Day],
    DATENAME(WEEKDAY, dt) AS Day_Name,
    CASE WHEN DATENAME(WEEKDAY, dt) IN ('Friday', 'Saturday') THEN 1 ELSE 0 END AS Is_Weekend
FROM DateSeq
OPTION (MAXRECURSION 0);
GO

-- 1.2 dim_account
CREATE TABLE dwh.dim_account (
    Account_Code    INT             NOT NULL PRIMARY KEY,
    Account_Name    VARCHAR(100)   NOT NULL,
    Account_Type    VARCHAR(30)    NOT NULL,
    Normal_Balance  VARCHAR(10)    NOT NULL,
    Statement       VARCHAR(10)    NOT NULL
);

INSERT INTO dwh.dim_account
SELECT Account_Code, Account_Name, Account_Type, Normal_Balance, Statement
FROM stg.Chart_of_Accounts;
GO

-- 1.3 dim_customer (includes -1 for Missing_Customer rows)
CREATE TABLE dwh.dim_customer (
    Customer_ID         INT             NOT NULL PRIMARY KEY,
    Customer_Name       VARCHAR(100)   NOT NULL,
    Segment             VARCHAR(30)    NOT NULL,
    Industry            VARCHAR(50)    NOT NULL,
    Credit_Limit        DECIMAL(18, 2)  NOT NULL,
    Payment_Terms_Days  INT             NOT NULL,
    Active              BIT             NOT NULL,
    Join_Date           DATE            NOT NULL
);

INSERT INTO dwh.dim_customer
VALUES (-1, 'Unknown Customer', 'Unknown', 'Unknown', 0.00, 0, 0, '2020-01-01');

INSERT INTO dwh.dim_customer
SELECT Customer_ID, Customer_Name, Segment, Industry, Credit_Limit, Payment_Terms_Days, CAST(Active AS BIT), Join_Date
FROM stg.Customers_Master;
GO

-- 1.4 dim_product (includes -1 for Opening_Balance rows without Product_ID)
CREATE TABLE dwh.dim_product (
    Product_ID          INT             NOT NULL PRIMARY KEY,
    Product_Name        VARCHAR(100)   NOT NULL,
    Category            VARCHAR(50)    NOT NULL,
    Stockable           BIT             NOT NULL,
    Base_Cost           DECIMAL(18, 2)  NOT NULL,
    List_Price          DECIMAL(18, 2)  NOT NULL,
    Delivery_Cost_Pct   DECIMAL(10, 4)  NOT NULL,
    Active              BIT             NOT NULL,
    Launch_Date         DATE            NOT NULL
);

INSERT INTO dwh.dim_product
VALUES (-1, 'Opening Balance / N/A', 'N/A', 0, 0.00, 0.00, 0.0000, 0, '2020-01-01');

INSERT INTO dwh.dim_product
SELECT Product_ID, Product_Name, Category, CAST(Stockable AS BIT), Base_Cost, List_Price, Delivery_Cost_Pct, CAST(Active AS BIT), Launch_Date
FROM stg.Products_Master;
GO

-- 1.5 dim_supplier
CREATE TABLE dwh.dim_supplier (
    Supplier_ID         INT             NOT NULL PRIMARY KEY,
    Supplier_Name       VARCHAR(100)   NOT NULL,
    Supplier_Tier       VARCHAR(30)    NOT NULL,
    Country             VARCHAR(50)    NOT NULL,
    Payment_Terms_Days  INT             NOT NULL,
    Avg_Lead_Time_Days  INT             NOT NULL,
    Active              BIT             NOT NULL,
    Annual_Spend_Budget DECIMAL(18, 2)  NOT NULL
);

INSERT INTO dwh.dim_supplier
SELECT Supplier_ID, Supplier_Name, Supplier_Tier, Country, Payment_Terms_Days, Avg_Lead_Time_Days, CAST(Active AS BIT), Annual_Spend_Budget
FROM stg.Suppliers_Master;
GO

-- 1.6 dim_department
CREATE TABLE dwh.dim_department (
    Department_ID       INT             NOT NULL PRIMARY KEY,
    Department_Name     VARCHAR(50)    NOT NULL,
    Manager             VARCHAR(100)   NOT NULL,
    Budget_2024         DECIMAL(18, 2)  NOT NULL
);

INSERT INTO dwh.dim_department
SELECT Department_ID, Department_Name, Manager, Budget_2024
FROM stg.Departments_Master;
GO


-- ============================================================================
-- 2. Build Fact Tables with Foreign Keys
-- ============================================================================

-- 2.1 fact_gl_entries
CREATE TABLE dwh.fact_gl_entries (
    Entry_ID        VARCHAR(20)     NOT NULL,
    Line_No         INT             NOT NULL,
    Date_Key        DATE            NOT NULL,
    Account_Code    INT             NOT NULL,
    Debit           DECIMAL(18, 2)  NOT NULL,
    Credit          DECIMAL(18, 2)  NOT NULL,
    Reference_Type  VARCHAR(50)     NOT NULL,
    Reference_ID    VARCHAR(50)     NOT NULL,
    [Description]   VARCHAR(255)    NULL,
    CF_Category     VARCHAR(30)     NULL,
    Customer_ID     INT             NULL,
    Supplier_ID     INT             NULL,
    Department_ID   INT             NULL,
    CONSTRAINT PK_fact_gl PRIMARY KEY (Entry_ID, Line_No),
    CONSTRAINT FK_gl_date FOREIGN KEY (Date_Key) REFERENCES dwh.dim_date(Date_Key),
    CONSTRAINT FK_gl_acct FOREIGN KEY (Account_Code) REFERENCES dwh.dim_account(Account_Code),
    CONSTRAINT FK_gl_cust FOREIGN KEY (Customer_ID) REFERENCES dwh.dim_customer(Customer_ID),
    CONSTRAINT FK_gl_supp FOREIGN KEY (Supplier_ID) REFERENCES dwh.dim_supplier(Supplier_ID),
    CONSTRAINT FK_gl_dept FOREIGN KEY (Department_ID) REFERENCES dwh.dim_department(Department_ID)
);

INSERT INTO dwh.fact_gl_entries
SELECT
    Entry_ID,
    Line_No,
    [Date] AS Date_Key,
    Account_Code,
    Debit,
    Credit,
    Reference_Type,
    Reference_ID,
    [Description],
    NULLIF(TRIM(REPLACE(CF_Category, CHAR(13), '')), '') AS CF_Category,
    CASE 
        WHEN Reference_Type IN ('Sales', 'Sales_Collection') AND Customer_ID IS NULL THEN -1
        ELSE CAST(Customer_ID AS INT)
    END AS Customer_ID,
    CAST(Supplier_ID AS INT) AS Supplier_ID,
    CAST(Department_ID AS INT) AS Department_ID
FROM stg.General_Ledger;
GO

CREATE INDEX IX_gl_date_acct ON dwh.fact_gl_entries (Date_Key, Account_Code) INCLUDE (Debit, Credit, Reference_Type);
GO

-- 2.2 fact_sales_invoices
CREATE TABLE dwh.fact_sales_invoices (
    Invoice_Number  VARCHAR(30)     NOT NULL PRIMARY KEY,
    Date_Key        DATE            NOT NULL,
    [Type]          VARCHAR(20)     NOT NULL,
    Customer_ID     INT             NOT NULL,
    Product_ID      INT             NOT NULL,
    Department_ID   INT             NOT NULL,
    Quantity        INT             NULL,
    Unit_Price      DECIMAL(18, 2)  NULL,
    Discount_Pct    DECIMAL(6, 2)   NULL,
    Amount          DECIMAL(18, 2)  NOT NULL,
    VAT_Pct         DECIMAL(6, 2)   NULL,
    VAT_Amount      DECIMAL(18, 2)  NOT NULL,
    Total_Amount    DECIMAL(18, 2)  NOT NULL,
    Cost            DECIMAL(18, 2)  NOT NULL,
    Payment_Status  VARCHAR(20)     NOT NULL,
    Payment_Date    DATE            NULL,
    Due_Date        DATE            NOT NULL,
    Data_Flag       VARCHAR(50)     NOT NULL,
    Is_Clean        BIT             NOT NULL,
    CONSTRAINT FK_sales_date FOREIGN KEY (Date_Key) REFERENCES dwh.dim_date(Date_Key),
    CONSTRAINT FK_sales_cust FOREIGN KEY (Customer_ID) REFERENCES dwh.dim_customer(Customer_ID),
    CONSTRAINT FK_sales_prod FOREIGN KEY (Product_ID) REFERENCES dwh.dim_product(Product_ID),
    CONSTRAINT FK_sales_dept FOREIGN KEY (Department_ID) REFERENCES dwh.dim_department(Department_ID)
);

INSERT INTO dwh.fact_sales_invoices
SELECT
    Invoice_Number,
    [Date] AS Date_Key,
    [Type],
    ISNULL(Customer_ID, -1) AS Customer_ID,
    ISNULL(Product_ID, -1) AS Product_ID,
    Department_ID,
    Quantity,
    Unit_Price,
    [Discount_%] AS Discount_Pct,
    Amount,
    [VAT_%] AS VAT_Pct,
    VAT_Amount,
    Total_Amount,
    Cost,
    Payment_Status,
    Payment_Date,
    Due_Date,
    ISNULL(NULLIF(TRIM(REPLACE(Data_Flag, CHAR(13), '')), ''), 'Clean') AS Data_Flag,
    CASE 
        WHEN Data_Flag LIKE '%Outlier%' OR Data_Flag LIKE '%Duplicate%' THEN 0 
        ELSE 1 
    END AS Is_Clean
FROM stg.Sales_Invoices;
GO

-- 2.3 fact_purchase_invoices
CREATE TABLE dwh.fact_purchase_invoices (
    Invoice_Number  VARCHAR(30)     NOT NULL PRIMARY KEY,
    Date_Key        DATE            NOT NULL,
    [Type]          VARCHAR(20)     NOT NULL,
    Supplier_ID     INT             NOT NULL,
    Product_ID      INT             NOT NULL,
    Department_ID   INT             NOT NULL,
    Quantity        INT             NULL,
    Unit_Price      DECIMAL(18, 2)  NULL,
    Discount_Pct    DECIMAL(6, 2)   NULL,
    Amount          DECIMAL(18, 2)  NOT NULL,
    VAT_Pct         DECIMAL(6, 2)   NULL,
    VAT_Amount      DECIMAL(18, 2)  NOT NULL,
    Total_Amount    DECIMAL(18, 2)  NOT NULL,
    Payment_Status  VARCHAR(20)     NOT NULL,
    Payment_Date    DATE            NULL,
    Due_Date        DATE            NOT NULL,
    Data_Flag       VARCHAR(50)     NOT NULL,
    Is_Clean        BIT             NOT NULL,
    CONSTRAINT FK_purch_date FOREIGN KEY (Date_Key) REFERENCES dwh.dim_date(Date_Key),
    CONSTRAINT FK_purch_supp FOREIGN KEY (Supplier_ID) REFERENCES dwh.dim_supplier(Supplier_ID),
    CONSTRAINT FK_purch_prod FOREIGN KEY (Product_ID) REFERENCES dwh.dim_product(Product_ID),
    CONSTRAINT FK_purch_dept FOREIGN KEY (Department_ID) REFERENCES dwh.dim_department(Department_ID)
);

INSERT INTO dwh.fact_purchase_invoices
SELECT
    Invoice_Number,
    [Date] AS Date_Key,
    [Type],
    Supplier_ID,
    ISNULL(Product_ID, -1) AS Product_ID,
    Department_ID,
    Quantity,
    Unit_Price,
    [Discount_%] AS Discount_Pct,
    Amount,
    [VAT_%] AS VAT_Pct,
    VAT_Amount,
    Total_Amount,
    Payment_Status,
    Payment_Date,
    Due_Date,
    ISNULL(NULLIF(TRIM(REPLACE(Data_Flag, CHAR(13), '')), ''), 'Clean') AS Data_Flag,
    CASE 
        WHEN Data_Flag LIKE '%Outlier%' THEN 0 
        ELSE 1 
    END AS Is_Clean
FROM stg.Purchase_Invoices;
GO