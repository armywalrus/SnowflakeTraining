-------------------------------- User Defined Functions ---------------------------------
-- Four things:
-- 	• First, how to see a list of all snowflakes functions with the show functions command.
-- 	• Second, how to create a SQL UDF using create function. 
-- 	• Third, how to create a Python UDF using create function. ​Specify language runtime handler.
--  • Fourth, calling UDF using select.
----------------------------------------------------------------------------------------
------ some basic bulit-in functions ------
SELECT ABS(-14); -- absolute value
SELECT UPPER ('upper'); -- makes a string uppercase
SELECT lower ('LOWER'); -- makes a string lowercase
SELECT INITCAP ('PrOpEr'); -- makes a string proper case

----------------------------------------------------------------------------------------
--- 1. How to see a list of all snowflakes functions with the show functions command ---
SHOW FUNCTIONS;

----------------------------------------------------------------------------------------
----------------- 2. How to create a SQL UDF using create function -----------------
------------------- Example UDF to show the highest price of an item -------------------
USE DATABASE TASTY_BYTES; -- Functions are stored in a database so we must declare a database. -- We can declare a schema but if we don't, the default is PUBLIC.
CREATE FUNCTION MAX_MENU_PRICE ()
    RETURNS NUMBER(5,2)
    COMMENT = 'Calculates the highest priced item in USD as a test UDF.' -- description
    AS
    $$
        SELECT MAX(SALE_PRICE_USD) FROM TASTY_BYTES.RAW_POS.MENU
    $$
    ;
----------------------------------------------------------------------------------------
SHOW FUNCTIONS;
----------------------------------------------------------------------------------------
SELECT MAX_MENU_PRICE();
SELECT TO_CHAR(MAX_MENU_PRICE(), '$990.00') AS "Max of Sale Price"; -- appear as currency

---------- Example UDF to show the highest price of an item, converted from USD ---------
CREATE FUNCTION MAX_MENU_PRICE_CONVERTED (USD_to_new NUMBER) -- will take an input, the conversion rate, designated as a number
    RETURNS NUMBER(5,2)
    COMMENT = 'Calculates the highest priced item and converts from USD as a test UDF.' -- description
    AS
    $$
        SELECT USD_to_new*MAX(SALE_PRICE_USD) FROM TASTY_BYTES.RAW_POS.MENU
    $$
    ;
----------------------------------------------------------------------------------------
SELECT MAX_MENU_PRICE_CONVERTED(1.35); -- 1.35 is used as Canadian exchange rate
SELECT 'CA$' || TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED(1.35)), '990.00') AS "Max of Sale Price"; -- appear as CAD 

----------------------------------------------------------------------------------------
----------------- 3. How to create a Python UDF using create function. -----------------
------------------------- ​Specify language, runtime, handler. --------------------------
USE DATABASE TASTY_BYTES; 
CREATE FUNCTION WINSORIZE (val NUMERIC, up_bound NUMERIC, low_bound NUMERIC)
    RETURNS NUMERIC    -- language, runtime_version and handler must come imemdiately after the returns statement
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.12'  -- a Snowflake-supported Python version like '3.12', not the Python version on your PC
    HANDLER = 'WINSORIZE_PY'
    COMMENT = 'Winsorizes in a given value using Python UDF for testing.' -- description
    AS
    $$
def WINSORIZE_PY (val, up_bound, low_bound): # do not indent to match the dollar signs like the video does
    if val > up_bound:
        return up_bound
    elif val < low_bound:
        return low_bound
    else:
        return val
    $$
    ; 
-- to drop a function: 
    -- Snowflake tells functions apart by their arguments as well as their name.
    -- Put the argument types -- NOT the  argument names -- inside the parentheses
    -- DROP FUNCTION WINSORIZE (NUMERIC, NUMERIC, NUMERIC);
----------------------------------------------------------------------------------------
-------------------------- 4. How to call a UDF using select ---------------------------
  SELECT WINSORIZE(12.0, 11.0, 4.0) as "Winsorized Value";



-----------------------------------------------------------------------------------------------------------------------
------------------------------------------------------ Winsorizing ----------------------------------------------------
-- Winsorizing (or winsorization) is a statistical method that limits extreme values in a dataset by replacing them with 
-- less extreme boundary values (such as specified percentiles) rather than deleting them. Named after Charles P. Winsor, 
-- it works like clipping in signal processing and keeps your total sample size intact.

-----------------------------------------------------------------------------------------------------------------------
------------------------------------------------------- Currencies ----------------------------------------------------
-- -- US Dollars:
-- SELECT TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '$990.00') AS "Max of Sale Price for USD";
-- -- Canadian dollars:
-- SELECT 'CA$' || TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED(1.35)), '990.00') AS "Max of Sale Price"; -- appear as CAD 
-- -- Euros:
-- SELECT '€' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for Euros";
-- -- Brazilian Real:
-- SELECT 'R$' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for BRL";
-- -- British Pounds:
-- SELECT '£' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for GBP";
-- -- Japanese Yen:
-- SELECT '¥' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '999,990')) AS "Max of Sale Price for JPY";
-- -- Mexican Pesos:
-- SELECT 'MX$' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for MXN";
-- -- Australian Dollars:
-- SELECT 'A$' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for AUD";
-- -- Indian Rupees:
-- SELECT '₹' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for INR";
-- -- Swiss Francs:
-- SELECT 'CHF ' || TRIM(TO_CHAR(MAX(MAX_MENU_PRICE_CONVERTED * 1.35), '990.00')) AS "Max of Sale Price for CHF";
----------------------------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------------------------
