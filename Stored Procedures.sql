------------------------------------------------------------------------------------
-------------------------------- Stored Procedures ---------------------------------
------------------------------------------------------------------------------------

--------------------------- Examine existing procedures: ---------------------------
SHOW PROCEDURES;

-- to filter on a specific prodcedure, run SHOW PROCEDURES; then run this:
SELECT *
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
    -- examples of built in procedures (4/34)
WHERE "name" ILIKE ANY ('%ASSOCIATE_SEMANTIC_CATEGORY_TAGS%',
                        '%STORE_CLASSIFICATION%',
                        '%SYSTEM$SEND_EMAIL%')
;

-- Alternative - LAST_QUERY_ID() is unreliable in VS Code
SHOW PROCEDURES
->> SELECT * FROM $1 -- uses pipe operator because LAST_QUERY_ID() is unreliable in VS Code
    WHERE "name" ILIKE ANY ('%ASSOCIATE_SEMANTIC_CATEGORY_TAGS%', '%STORE_CLASSIFICATION%',
                            '%SYSTEM$SEND_EMAIL%')
;
------------------------------------------------------------------------------------
-- SCEMARIO:
-- Using TASTY_BYTES transaction data, exclude data that is older than 180 days.
--  The transaction data spans two tables:
-- 	    • TASTY_BYTES.RAW_POS.ORDER_HEADER, which is basic info about the order, ​one row per order
-- 	    • TASTY_BYTES.RAW_POS.ORDER_DETAILS, ​which has a row per item per order. ​
-- 		    ○ If someone ordered multiple items in a single order, ​each item would be in a different row. ​
--  Here we'll work with the ORDER_HEADER table.

----------------------------- Working with variables: ------------------------------
-- Examine the ORDER_HEADER table
SELECT * FROM TASTY_BYTES.RAW_POS.ORDER_HEADER;

-- Check the date range of the ORDER_HEADER table;
SELECT MIN(ORDER_TS), MAX(ORDER_TS), FROM TASTY_BYTES.RAW_POS.ORDER_HEADER;

-- Set the max of the ORDER_TS (Order Timestamp) as a variable suing SET
SET MAX_TS = (SELECT MAX(ORDER_TS) FROM TASTY_BYTES.RAW_POS.ORDER_HEADER);

    -- Use the $ to run the MAX_TS variable
    SELECT $MAX_TS;

    -- subtract 180 days from ​that max timestamp variable: use this to check the cutoff timestamp variable value is correct
    SELECT DATEADD(DAY, -180, $MAX_TS);

-- Subtract 180 days from ​that max timestamp variable and ​save that as the cutoff timestamp using SET
SET CUTOFF_TIMESTAMP = DATEADD(day, -180, $MAX_TS);

-- Check the cutoff timestamp variable values matches 180 days from ​that max timestamp of the table
SELECT MAX(ORDER_TS) FROM TASTY_BYTES.RAW_POS.ORDER_HEADER WHERE ORDER_TS < $CUTOFF_TIMESTAMP;


----------------------- Snowflake Scripting (used like TSQL) -----------------------
-- Structure:
--	• You can start with DECLARE and then declare variables.
--		○ This part is optional. 
--	• Then you have a BEGIN statement. 
--		○ This is not optional. 
--	• Then you can add exceptions in case an error occurs. 
--		○ This is optional. 
--	• Finally, you finish with an END statement. 

-- Select database
USE DATABASE TASTY_BYTES;

CREATE OR REPLACE PROCEDURE DELETE_OLDER_DATA()
    RETURNS BOOLEAN
    LANGUAGE SQL
    COMMENT = 'Drops all orders that are over 180 days old as a test procedure.' -- description
    AS    
    $$
    DECLARE 
        MAX_TS TIMESTAMP;
        CUTOFF_TS TIMESTAMP;
    BEGIN
        MAX_TS := (SELECT MAX(ORDER_TS) FROM TASTY_BYTES.RAW_POS.ORDER_HEADER);
        CUTOFF_TS := (SELECT DATEADD(DAY, -180, :MAX_TS)); 
        DELETE FROM TASTY_BYTES.RAW_POS.ORDER_HEADER
        WHERE ORDER_TS < :CUTOFF_TS;
    END;
    $$
      ;

------------------------------------------------------------------------------------
-- Verify our DELETE_OLDER_DATA exists

-- SHOW PROCEDURES;
-- SELECT * FROM TABLE(RESULT_SCAN(LAST_QUERY_ID(-1)))
-- WHERE "name" = 'DELETE_OLDER_DATA';

SHOW PROCEDURES
->> SELECT * FROM $1 -- uses pipe operator because LAST_QUERY_ID() is unreliable in VS Code
    WHERE "name" ILIKE ANY '%DELETE_OLDER_DATA%';
    
------------------------------------------------------------------------------------
-- to learn more about our stored procedure:
DESCRIBE PROCEDURE DELETE_OLDER_DATA();

------------------------------------------------------------------------------------
-- Call the procedure:
-- USE DATABASE TASTY_BYTES;
-- USE SCHEMA RAW_POS;
CALL DELETE_OLDER_DATA();

-- Check to see if the MIN date has changed
SET MIN_TS = (SELECT MIN(ORDER_TS) FROM TASTY_BYTES.RAW_POS.ORDER_HEADER);
SELECT DISTINCT
CAST($MIN_TS AS DATE) AS MIN_TS,
CAST($CUTOFF_TIMESTAMP AS DATE) AS CUTOFF_TS,
   CASE 
        WHEN CAST($MIN_TS AS DATE) = CAST($CUTOFF_TIMESTAMP AS DATE) THEN 'Y'
    END AS "VALUE MATCH"
FROM TASTY_BYTES.RAW_POS.ORDER_HEADER;
------------------------------------------------------------------------------------
------------------------------------------------------------------------------------
-- In the procedure, $MAX_TS should be :MAX_TS.

-- In Snowflake, the first character matters:

-- $ sign means "a variable set outside the procedure, in my session." Your procedure isn't allowed to read those, so it errors.
-- : colon means "a variable I declared inside this procedure." That's what MAX_TS is.

-- not needed:  CUTOFF_TS := (SELECT DATEADD(DAY, -180, DATEADD(YEAR, -5, :MAX_TS))); -- subtracted add'tl 5 years or all data would be deleted in 2026