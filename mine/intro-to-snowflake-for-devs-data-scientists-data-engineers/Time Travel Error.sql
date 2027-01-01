------- METHOD 3: Querying a table using the Query ID
SELECT $GOOD_DATA_QUERY_ID; -- 01c847f6-0209-b9d9-0010-9cf60029103e (new)

-- Use the BEFORE keyword since we want data before this ID was run
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
BEFORE(STATEMENT => $GOOD_DATA_QUERY_ID);

-- error: "Statement 01c847f6-0209-b9d9-0010-9cf600291042 cannot be used to specify time for time travel query." 
-- CoCo said the LAST_QUERY_ID() captured a VS Code extension background query instead of what I wanted. 
-- I had CoCo locate the correct Query ID and reset the variable.

-- Why it failed: 
-- $GOOD_DATA_QUERY_ID holds the wrong query ID. You ran SET GOOD_DATA_QUERY_ID = LAST_QUERY_ID();, but just before that the VS Code extension ran its own background desc result '…' statement (01c847f6…1042). LAST_QUERY_ID() picked up that statement instead of your SELECT, and Time Travel can't use a DESCRIBE as a reference point.

-- Fix: point BEFORE at the bad UPDATE's query ID (01c847fe-0209-b985-0010-9cf60028d17e) and read TRUCK_DEV:
SET BAD_UPDATE_QUERY_ID = '01c847fe-0209-b985-0010-9cf60028d17e';
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
BEFORE(STATEMENT => $BAD_UPDATE_QUERY_ID);

To actually restore the data:
CREATE OR REPLACE TABLE TASTY_BYTES.RAW_POS.TRUCK_DEV AS
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
BEFORE(STATEMENT => $BAD_UPDATE_QUERY_ID);

-- In future, to capture a query ID safely, pass the ID explicitly.
-- Here are ways that don't depend on statement order.

-- 1. Look it up in query history after the fact
-- Filter on the statement's own text and type so background statements can't match:
SELECT query_id, start_time, execution_status, query_text
FROM TABLE(TASTY_BYTES.INFORMATION_SCHEMA.QUERY_HISTORY(RESULT_LIMIT => 1000))
WHERE query_type = 'UPDATE'
  AND query_text ILIKE '%TRUCK_DEV%'
  AND execution_status = 'SUCCESS'
ORDER BY start_time DESC;

-- Choose the row you want, then paste its ID as a literal:
SET BAD_UPDATE_QUERY_ID = '01c847fe-0209-b985-0010-9cf60028d17e';

-- 2. Copy it from the results panel
-- When you run a statement in VS Code, the Snowflake results panel shows that statement's query ID. Copy it from there into SET as a literal.



-- 3. Skip query IDs: save a timestamp before the risky change
-- SET GOOD_DATA_TIMESTAMP = CURRENT_TIMESTAMP();
-- -- ...run the UPDATE...
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
AT(TIMESTAMP => $GOOD_DATA_TIMESTAMP);

-- CURRENT_TIMESTAMP() is evaluated in your own statement, so nothing the extension runs can change it. 
-- Of the three, this is the most reliable for "bookmark the good state, then change data."
-- Use BEFORE(STATEMENT => …) with the ID of the statement that changed the data, not a SELECT you ran beforehand.


-- You don't need it. I steered you toward the UPDATE ID, but your approach of bookmarking a good-data query works fine. Your good-data SELECT was 01c847f6-0209-b9d9-0010-9cf60029103e, and this query runs and returns the correct years:

SET GOOD_DATA_QUERY_ID = '01c847f6-0209-b9d9-0010-9cf60029103e';
SELECT * FROM TASTY_BYTES.RAW_POS.TRUCK_DEV
AT(STATEMENT => $GOOD_DATA_QUERY_ID);

-- What went wrong: your variable holds …1042, which is the extension's background desc result '01c847f6-0209-b9d9-0010-9cf60029103e' statement. That ID is one character off from your real query, which ends in …103e. The background statement ran right after your SELECT, so LAST_QUERY_ID() picked it up instead.
-- To reliably get a good-data query's ID, look it up by its text instead of using LAST_QUERY_ID().
