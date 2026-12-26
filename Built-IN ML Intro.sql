-- with forecast and anomaly detection,you have to run ​a create command to create the model
-- The syntax for calling top insights and classification - they're inside the select statements. ​

---- Four built-in learning capabilities:
-- 1. Forecasting
-- 2. Anomaly Detection
-- 3. Top Insights
-- 4. Classification

-- ============================================================

USE DATABASE TASTY_BYTES;
USE SCHEMA ANALYTICS;

-- ============================================================
-- PRELIMINARY ACTIONS
-- ============================================================

-- Explore the data

-- Review the available order data.
    -- Inspect the order view to see its available columns,
    -- data types, and sample records before building ML queries.

SELECT *
FROM TASTY_BYTES.ANALYTICS.ORDERS_V
LIMIT 20;

-- Review customer loyalty data.
    -- Inspect the order view to see its available columns,
    -- data types, and sample records before building ML queries.
SELECT *
FROM TASTY_BYTES.ANALYTICS.CUSTOMER_LOYALTY_METRICS_V
LIMIT 20;

-- Prepare daily sales data for future sue
-- Aggregate orders by date, creates the time-series data needed for forecasting
    -- ORDER_TOTAL represents the order amount including applicable taxes and discounts as represented in the source data.    
    -- A temporary table lets us create that dataset once and reuse it in both Forecasting and Anomaly Detection

CREATE OR REPLACE TEMP TABLE TB_DAILY_SALES AS
SELECT
    -- Convert ORDER_TS to a date, removing the time portion
    -- so orders on the same day can be grouped together.
    CAST(ORDER_TS AS DATE) AS SALES_DATE,

    -- Calculate total sales for each day.
    SUM(ORDER_TOTAL)::FLOAT AS DAILY_SALES

FROM TASTY_BYTES.RAW_POS.ORDER_HEADER

GROUP BY SALES_DATE
ORDER BY SALES_DATE;

SELECT *
FROM TB_DAILY_SALES
ORDER BY SALES_DATE;


-- ============================================================
-- 1. FORECASTING
    -- OBJECTIVE:
        -- Predict future daily sales using historical sales data
        -- The model learns from SALES_DATE and DAILY_SALES.

-- Create and train a Snowflake Forecast model named TB_SALES_FORECAST.
    -- INPUT_DATA specifies the temporary table containing historical sales.
    -- TIMESTAMP_COLNAME identifies SALES_DATE as the time-series column
        -- used to establish the chronological order of the data.
    -- TARGET_COLNAME identifies DAILY_SALES as the value the model
        -- will learn from and predict.
CREATE OR REPLACE SNOWFLAKE.ML.FORECAST TB_SALES_FORECAST(
    INPUT_DATA => TABLE(TB_DAILY_SALES),
    TIMESTAMP_COLNAME => 'SALES_DATE',
    TARGET_COLNAME => 'DAILY_SALES'
);

-- Predict the next 7 days.
SELECT *
FROM TABLE(
    TB_SALES_FORECAST!FORECAST(
        FORECASTING_PERIODS => 7
    )
);
-- The purpose of the query is to produce predicted daily sales for the next seven days, along with uncertainty ranges.
    -- This tells a business analyst:
        -- - FORECAST: Expected sales.
        -- - LOWER_BOUND: Lower end of the prediction range.
        -- - UPPER_BOUND: Upper end of the prediction range.
        -- The practical use is planning. A manager can use the expected sales to help estimate inventory, staffing, and revenue.

-- ============================================================
-- 2. ANOMALY DETECTION
    -- OBJECTIVE:
        -- Identify unusually high or low daily sales.
--
-- The model learns normal historical sales patterns.
-- It then evaluates newer data for unusual observations.
-- ============================================================

-- STEP 1: Separate the daily sales data into two groups.--
    -- TRAINING DATA:
    -- Older sales records used to train the model.   
    -- EVALUATION DATA:
    -- The most recent seven calendar dates, which the model
        -- will examine for unusual sales.

-- Create the training table using all dates except the
    -- most recent seven calendar dates.
    -- reserves the newest sev7en days of sales data so the model can check them for anomalies 
        -- without having already learned from them

CREATE OR REPLACE TEMP TABLE TB_DAILY_SALES_TRAIN AS
SELECT *
FROM TB_DAILY_SALES
WHERE SALES_DATE < (
    SELECT DATEADD(DAY, -6, MAX(SALES_DATE))
    FROM TB_DAILY_SALES
);


-- Create the evaluation table using the most recent
    -- seven calendar dates.
-- Model checks these records to see whether any sales values are unusually high or low compared with 
    --the patterns it learned
-- The model say why idenitfied anomalies occur. It identifies the date/s worth investigating.

CREATE OR REPLACE TEMP TABLE TB_DAILY_SALES_EVAL AS
SELECT *
FROM TB_DAILY_SALES
WHERE SALES_DATE >= (
    SELECT DATEADD(DAY, -6, MAX(SALES_DATE))
    FROM TB_DAILY_SALES
);


-- STEP 2: Create and train the anomaly detection model.
    -- INPUT_DATA specifies the historical training data.
    -- TIMESTAMP_COLNAME identifies the date column.
    -- TARGET_COLNAME identifies the sales values being analyzed.
    -- LABEL_COLNAME is empty because we are not supplying
        -- previously identified anomaly labels.

CREATE OR REPLACE SNOWFLAKE.ML.ANOMALY_DETECTION
    TB_SALES_ANOMALY(
        INPUT_DATA => TABLE(TB_DAILY_SALES_TRAIN),
        TIMESTAMP_COLNAME => 'SALES_DATE',
        TARGET_COLNAME => 'DAILY_SALES',
        LABEL_COLNAME => ''
    );


-- STEP 3: Identify unusual sales days.--
    -- INPUT_DATA now uses the evaluation table, not the
    -- training table. Its dates occur after the training dates.

SELECT *
FROM TABLE(
    TB_SALES_ANOMALY!DETECT_ANOMALIES(
        INPUT_DATA => TABLE(TB_DAILY_SALES_EVAL),
        TIMESTAMP_COLNAME => 'SALES_DATE',
        TARGET_COLNAME => 'DAILY_SALES'
    )
);

-- identify days when sales were unusual enough that someone should investigate what happened.
    -- Column	Meaning
    -- TS	Date being evaluated.
    -- Y	Actual sales for that date.
    -- FORECAST	Sales the model expected based on historical patterns.
    -- LOWER_BOUND	Lower end of the expected sales range.
    -- UPPER_BOUND	Upper end of the expected sales range.
    -- IS_ANOMALY	Whether the model considers the actual sales unusual.
    -- PERCENTILE	How unusual the observation is relative to the model's expected distribution.
    -- DISTANCE	How far the actual value is from the expected value, measured in standardized units.
    -- SERIES	Identifies the time series. Blank here because you have only one sales series.

-- results show one flagged anonmaly on 10/26/2022 -- shows as TRUE in column IS_ANOMALY
    -- the actual sales (column Y) is outside of the lower and upper bounds.
    -- The other six dates are FALSE because their actual sales fell within the model's expected ranges.

-- What would a business analyst do with this?
    -- Imagine you were monitoring daily sales for a restaurant business.
        -- October 26 gets flagged. You might investigate:
        -- - Was a food truck unavailable that day?
        -- - Was there unusually bad weather?
        -- - Were there supply or inventory problems?
        -- - Was there a reporting or data issue?
        -- - Was there an unexpected drop in customer orders?
 
-- ============================================================
-- 3. TOP INSIGHTS
    -- OBJECTIVE:
    -- Identify which regions and menu categories contribute
    -- to differences in sales.
--
-- Compare two groups of dates:
-- CONTROL = Earlier period
-- TEST    = Later period
--
-- This is an exploratory comparison, not a causal experiment.
    -- We're comparing two groups of sales data to look for differences, but we aren't proving what caused those differences.

-- Build the input table for Top Insights.
    -- Result: one row per period, region and menu category.
    -- Far fewer rows than before, to avoid running out of memory.
CREATE OR REPLACE TEMP TABLE TB_SALES_INSIGHTS AS

-- Find the newest order date in the data.
    -- Used instead of today's date because the data is older.
WITH LAST_DAY AS (
    SELECT MAX(DATE(ORDER_TS)) AS MAX_DATE
    FROM TASTY_BYTES.RAW_POS.ORDER_HEADER
)

SELECT
    -- IS_TEST column: which period the sales belong to.
        -- TRUE  = latest 30 days of data
        -- FALSE = the 30 days before that
    DATE(OH.ORDER_TS) >= DATEADD(DAY, -29, L.MAX_DATE) AS IS_TEST,

    -- Categories to compare.
    T.REGION,
    M.ITEM_CATEGORY,

    -- Total sales for each period, region and category.
    SUM(OD.PRICE)::FLOAT AS SALES_METRIC

FROM TASTY_BYTES.RAW_POS.ORDER_HEADER OH

-- Attach the newest date to every order.
CROSS JOIN LAST_DAY L

-- Get each order's region from its truck.
JOIN TASTY_BYTES.RAW_POS.TRUCK T
    ON OH.TRUCK_ID = T.TRUCK_ID

-- Get the line items in each order.
JOIN TASTY_BYTES.RAW_POS.ORDER_DETAIL OD
    ON OH.ORDER_ID = OD.ORDER_ID

-- Get each item's menu category.
JOIN TASTY_BYTES.RAW_POS.MENU M
    ON OD.MENU_ITEM_ID = M.MENU_ITEM_ID

-- Keep only the latest 60 days (two 30-day periods).
WHERE DATE(OH.ORDER_TS) >= DATEADD(DAY, -59, L.MAX_DATE)

-- One total for each combination.
GROUP BY IS_TEST, T.REGION, M.ITEM_CATEGORY;


-- Review the comparison groups.
    -- compares test records with non-test records in TB_SALES_INSIGHTS.
--  It splits the rows into groups by the value of IS_TEST (GROUP BY IS_TEST), 
    --then returns one line per group with:
        -- IS_TEST: the group's value, such as TRUE or FALSE
        -- RECORD_COUNT: the number of rows in that group
        -- AVERAGE_SALES: the average of SALES_METRIC for that group
SELECT
    IS_TEST,
    COUNT(*) AS RECORD_COUNT,
    AVG(SALES_METRIC) AS AVERAGE_SALES
FROM TB_SALES_INSIGHTS
GROUP BY IS_TEST;

-- Test records can get flagged so they can be kept in the data but left out of real reporting.

-- Create the Top Insights instance.
    -- TB_SALES_TOP_INSIGHTS is the object used to call GET_DRIVERS.
    -- Unlike FORECAST and ANOMALY_DETECTION, no input data is supplied
    -- at creation and no model is stored for reuse. The data is passed
    -- in when the analysis is run.

CREATE OR REPLACE SNOWFLAKE.ML.TOP_INSIGHTS
    TB_SALES_TOP_INSIGHTS();


-- Identify the dimensions associated with sales differences.
SELECT *
FROM TABLE(
    TB_SALES_TOP_INSIGHTS!GET_DRIVERS(
        INPUT_DATA => TABLE(TB_SALES_INSIGHTS),
        LABEL_COLNAME => 'IS_TEST',
        METRIC_COLNAME => 'SALES_METRIC'
    )
);

-- output:
--   compares sales in a Control group versus a Test group and identifies which combinations of item categories and regions contributed most to the difference.

    -- The main thing to look at is CONTRIBUTOR and CONTRIBUTION. 
        --These tell you which combinations of menu category and region are associated with the difference in sales between your two groups.

    -- 1. Start with the Overall row
    -- Metric	Value
    -- Control sales	$44,979,140.25
    -- Test sales	$44,408,362.50
    -- Contribution	-$570,777.75
    -- Growth rate	-1.27%
    -- The overall result tells you:
    -- - The Control group had approximately $44.98 million in sales.
    -- - The Test group had approximately $44.41 million.
    -- - Sales in the Test group were approximately $570,778 lower.
    -- - That represents a 1.27% decrease relative to Control.  <-- overall BLUF
--This is the overall difference that the remaining rows help break down.


-- What each column means
-- Column	What it tells you
-- CONTRIBUTOR	The combination of conditions identifying a particular segment of the data. you should not simply add all the contributor rows together.
-- METRIC_TEST	The sales metric for that segment in the Test group.
-- CONTRIBUTION	The dollar difference between Test and Control for that segment.  the actual dollar difference. A negative number means sales decreased. A positive number means sales increased.
-- METRIC_CONTROL	The sales metric for that segment in the Control group.
-- RELATIVE_CONTRIBUTION	How much that segment contributed to the overall difference, expressed as a proportion. This tells you how large that segment's contribution was relative to the overall difference.
    -- if the relative contribution is 0.77015 for a line tiem, or approximately 77%, that means this segment's decrease represents approximately 77% of the overall decrease in sales.
    -- Notice that this is a proportion of the overall difference, not a percentage decrease in the segment's own sales.
    -- Also, a relative contribution can be negative when a segment moves in the opposite direction from the overall result.

-- GROWTH_RATE	The percentage change from Control to Test for that segment. This tells you the percentage change in sales between Control and Test.
--     This is different from relative contribution:
        -- - Relative contribution: How much did this segment contribute to the overall dollar difference?
        -- - Growth rate: How much did sales change within this segment, percentage-wise?

-- What should you take away from this output?

-- 1. Overall sales decreased: Test sales were approximately $571K lower than Control, a 1.27% decrease.
-- 2. Main items outside Maharashtra are a major contributor: This segment accounts for approximately 77% of the overall decrease.
-- 3. Massachusetts Main-item sales experienced a notable decline: Sales decreased approximately $253K, or 4.24%.
-- 4. Not every segment declined: Non-Main items and Desserts in Maharashtra actually increased slightly.
-- 5. The declines are not evenly distributed: Some segments experienced larger dollar decreases than others, and some experienced larger percentage decreases.

-- One important distinction: This output identifies segments associated with the difference between Control and Test.
-- It does not establish why sales changed or prove that a particular factor caused the decrease.

-- ============================================================
-- ============================================================
-- 4. CLASSIFICATION
-- OBJECTIVE:
-- Predict whether a customer will make a future purchase.
--
-- Customer purchase history is used to create a training
-- dataset. Orders before 2022-08-04 describe the customer.
-- Orders in the 90 days after show whether they bought again.
--
-- This example uses customer order activity as a proxy
-- for repeat purchasing behavior.
-- ============================================================

-- Build customer-level purchase history.
    -- creates a customer-level dataset by summarizing each customer's purchase history into a set of features (measurements).
    -- Every calculated column describes something a customer does when purchasing
        -- - ORDER_COUNT — how often they buy.
        -- - TOTAL_SPEND — how much they spend.
        -- - AVG_ORDER_VALUE — how much they typically spend per purchase.
        -- - LAST_ORDER_DATE — when they last bought something (before 2022-08-04).
        -- - DAYS_SINCE_LAST_ORDER — how long ago that was.
        -- - PURCHASED_RECENTLY — whether they bought in the 90 days after 2022-08-04.
    -- These are all measures of purchasing activity over time. Together, they describe a customer's purchasing behavior.
CREATE OR REPLACE TEMP TABLE TB_CUSTOMER_PURCHASES AS
SELECT
    CUSTOMER_ID,
    COUNT_IF(ORDER_TS < '2022-08-04') AS ORDER_COUNT,
    SUM(IFF(ORDER_TS < '2022-08-04', ORDER_TOTAL, NULL))::FLOAT AS TOTAL_SPEND,
    AVG(IFF(ORDER_TS < '2022-08-04', ORDER_TOTAL, NULL))::FLOAT AS AVG_ORDER_VALUE,
    MAX(IFF(ORDER_TS < '2022-08-04', ORDER_TS, NULL)) AS LAST_ORDER_DATE,
    DATEDIFF(DAY, LAST_ORDER_DATE, '2022-08-04'::DATE) AS DAYS_SINCE_LAST_ORDER,
    COUNT_IF(ORDER_TS >= '2022-08-04') > 0 AS PURCHASED_RECENTLY
FROM TASTY_BYTES.RAW_POS.ORDER_HEADER
WHERE CUSTOMER_ID IS NOT NULL
  AND ORDER_TS < '2022-11-02'
GROUP BY CUSTOMER_ID
HAVING COUNT_IF(ORDER_TS < '2022-08-04') > 0;


-- Review customer-level features.
    -- review the output to verify that your customer-level features were created correctly before using them in the model
    -- Specifically, you want to confirm:
        -- 1. One row per customer: GROUP BY CUSTOMER_ID should produce one summarized record per customer, not one row per order.
        --    If your goal is to understand or predict customer behavior, you want the model to learn from characteristics of each customer.
                -- For example, it might learn patterns such as:
                -- - Customers who order frequently tend to spend more.
                -- - Customers who haven't purchased recently may be more likely to stop purchasing.
                -- - Customers with higher average order values may behave differently from customers who make smaller purchases.
        -- 2. Calculations make sense: ORDER_COUNT, TOTAL_SPEND, and AVG_ORDER_VALUE should reflect each customer's purchase history.
        -- 3. Dates are reasonable: LAST_ORDER_DATE should be the most recent transaction before 2022-08-04.
        -- 4. Boolean logic works: PURCHASED_RECENTLY should be TRUE only for customers who ordered in the following 90 days.
SELECT *
FROM TB_CUSTOMER_PURCHASES
LIMIT 20;


-- Train a classification model.
    -- The target is whether the customer purchased again -- the outcome you want the model to learn to predict.
    -- this is created in step 1. you could create other targets in step 1 such as:
        -- Create a spending category for each customer.
                    -- CASE
                    --     WHEN SUM(ORDER_TOTAL) < 400 THEN 'Low'
                    --     WHEN SUM(ORDER_TOTAL) < 700 THEN 'Medium'
                    --     ELSE 'High'
                    -- END AS SPENDING_LEVEL
        -- Train the model:
            -- - Target: SPENDING_LEVEL
            -- - Input features: ORDER_COUNT, AVG_ORDER_VALUE, PURCHASED_RECENTLY
    -- The model looks for patterns in the other customer features (ORDER_COUNT, TOTAL_SPEND, AVG_ORDER_VALUE, etc.) that help it predict that outcome.

-- tell Snowflake which column is the target.
-- The ID and date columns are left out of the features.
CREATE OR REPLACE SNOWFLAKE.ML.CLASSIFICATION
    TB_PURCHASE_CLASSIFIER(
        INPUT_DATA => SYSTEM$QUERY_REFERENCE(
            'SELECT * EXCLUDE (CUSTOMER_ID, LAST_ORDER_DATE) FROM TB_CUSTOMER_PURCHASES'
        ),
        TARGET_COLNAME => 'PURCHASED_RECENTLY'
    );


-- Predict customer purchasing behavior.
-- Uses history up to 2022-11-02 to predict the next 90 days.
SELECT
    CUSTOMER_ID,
    COUNT(*) AS ORDER_COUNT,
    SUM(ORDER_TOTAL)::FLOAT AS TOTAL_SPEND,
    AVG(ORDER_TOTAL)::FLOAT AS AVG_ORDER_VALUE,

    TB_PURCHASE_CLASSIFIER!PREDICT(
        INPUT_DATA => OBJECT_CONSTRUCT(
            'ORDER_COUNT', COUNT(*),
            'TOTAL_SPEND', SUM(ORDER_TOTAL)::FLOAT,
            'AVG_ORDER_VALUE', AVG(ORDER_TOTAL)::FLOAT,
            'DAYS_SINCE_LAST_ORDER',
                DATEDIFF(DAY, MAX(ORDER_TS), '2022-11-02'::DATE)
        )
    ) AS PREDICTION

FROM TASTY_BYTES.RAW_POS.ORDER_HEADER
WHERE CUSTOMER_ID IS NOT NULL
  AND ORDER_TS < '2022-11-02'
GROUP BY CUSTOMER_ID
LIMIT 20;

-- Targeting: the output is joined to customer contact data, filtered to scores below a cutoff the business chooses (for example, 0.5), and passed to the email platform as the audience for a retention offer.
-- Forecasting: the scores are summed across the customer base to give the expected number of repeat purchasers for the next 90 days, which feeds sales and inventory plans.
-- Monitoring: each scoring run is stored with its date, and the expected repeat rate (the average score) is tracked over time. A decline prompts an investigation.