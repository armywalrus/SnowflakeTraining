
USE SCHEMA RAW_POS;
SHOW TABLES;
ALTER TABLE TASTY_BYTES.RAW_POS.MENU SET DATA_RETENTION_TIME_IN_DAYS = 90;
SHOW TABLES;
--------------------------------------------------------------------------------------------------------------------------------------
-- Clone the table so you don't mess with real data
CREATE OR REPLACE TABLE TASTY_BYTES.RAW_POS.TRUCK_DEV
    CLONE TASTY_BYTES.RAW_POS.TRUCK;
-- Run a query on that clone table just to make sure it worked
SELECT 
    T.TRUCK_ID,
    T.YEAR,
    T.MAKE,
    T.MODEL
FROM TASTY_BYTES.RAW_POS.TRUCK_DEV T;
-- Correct age calculation  - NEW COLUMN CONTAINING AGE OF EACH TRUCK
SELECT 
    T.TRUCK_ID,
    T.YEAR,
    T.MAKE,
    T.MODEL,
    (YEAR(CURRENT_DATE()) - T.YEAR) AS TRUCK_AGE
FROM TASTY_BYTES.RAW_POS.TRUCK_DEV T;
--------------------------------------------------------------------------------------------------------------------------------------
------- METHOD 1: Querying a table as of a particular timestamp
------- To show how you can do time travel relative to a particular timestamp as of the time a particular past query was run, 
------- save the current query ID and current timestamp, using Snowflake variables, using the SET command.
------- Use variables by putting the dollar sign in front of them
-- record the most recent query id, when data was still correct. 
SET GOOD_DATA_QUERY_ID = LAST_QUERY_ID(); -- pulls the ID of the last run query
SELECT $GOOD_DATA_QUERY_ID;
SET GOOD_DATA_QUERY_ID = '01c847f6-0209-b9d9-0010-9cf60029103e';
SELECT $GOOD_DATA_QUERY_ID;
-- record the time, when the data was still correct
SET GOOD_DATA_TIMESTAMP = CURRENT_TIMESTAMP;
SELECT $GOOD_DATA_TIMESTAMP;
--selecting variables
SELECT $GOOD_DATA_QUERY_ID, $GOOD_DATA_TIMESTAMP;
SHOW VARIABLES; -- show all variables
-- making the TRUCK AGE COLUMN data intentionally wrong  by dividing instead of subtracting: 
SELECT 
    T.TRUCK_ID,
    T.YEAR,
    T.MAKE,
    T.MODEL,
    (YEAR(CURRENT_DATE()) / T.YEAR) AS TRUCK_AGE
FROM TASTY_BYTES.RAW_POS.TRUCK_DEV T;
-- make another up the data using UPDATE instead of making a new column - fill in year column with incorrect numbers
UPDATE TASTY_BYTES.RAW_POS.TRUCK_DEV T
    SET T.YEAR =  (YEAR(CURRENT_DATE()) / T.YEAR) ;
SELECT 
    T.TRUCK_ID,
    T.YEAR,
    T.MAKE,
    T.MODEL
FROM TASTY_BYTES.RAW_POS.TRUCK_DEV T;
-- Select the good data using the GOOD_DATA_TIMESTAMP variable we made earlier
SELECT $GOOD_DATA_TIMESTAMP,* FROM TASTY_BYTES.RAW_POS.TRUCK_DEV 
AT(TIMESTAMP => $GOOD_DATA_TIMESTAMP);
 -- this directly inserts the value of the GOOD_DATA_TIMESTAMP variable to make it clear what is happening
    -- get the timestamp itself:
    SELECT $GOOD_DATA_TIMESTAMP;
   -- insert it directly:
    SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV 
    -- The timestamp we copied and are using here is a string
    -- We must use the colon :: operator to convert it into a timestamp so Snowflake knows that's what it is
    AT(TIMESTAMP => '2026-11-08 12:41:04.090 -0800' :: TIMESTAMP_LTZ);
--------------------------------------------------------------------------------------------------------------------------------------
------- METHOD 2: Querying a table as of a certain number of seconds in the past
----- Specifying an offset in seconds relative to the current time
-- Calculate the offset so we know what number of seconds to use, using TIMESTAMPDIFF, which takes three arguments - increment, first timestamp, second timestamp:
SELECT TIMESTAMPDIFF(SECOND,CURRENT_TIMESTAMP,$GOOD_DATA_TIMESTAMP); -- CAN DO MINUTE, HOUR, DAY, maybe more
-- use the number of seconds displayed in the next query
-- query using OFFSET
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV 
AT(OFFSET => -2104);
--------------------------------------------------------------------------------------------------------------------------------------
------- METHOD 3: Querying a table using the Query ID
SELECT $GOOD_DATA_QUERY_ID; -- 01c847f6-0209-b9d9-0010-9cf60029103e
-- error: "Statement 01c847f6-0209-b9d9-0010-9cf600291042 cannot be used to specify time for time travel query." CoCo said the LAST_WUERY_ID() captured
-- a VS Code extension background query instead of what I wanted. I had CoCo locate the correct Query ID and reset the variable.
-- Use the BEFORE keyword since we want data before this ID was run
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
BEFORE(STATEMENT => $GOOD_DATA_QUERY_ID);
SET GOOD_DATA_QUERY_ID = '01c847f6-0209-b9d9-0010-9cf60029103e';
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
AT(STATEMENT => $GOOD_DATA_QUERY_ID);

--------------------------------------------------------------------------------------------------------------------------------------
---- to restore the data using the GOOD_DATA_QUERY_ID variable we made:
CREATE OR REPLACE TABLE TASTY_BYTES.RAW_POS.TRUCK_DEV AS
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
BEFORE(STATEMENT => $GOOD_DATA_QUERY_ID);

SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV;