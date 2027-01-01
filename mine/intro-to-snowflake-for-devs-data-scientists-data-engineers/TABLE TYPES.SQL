------------------------ Permanent, Transient, and Temporary tables ------------------------
------ Table creation ------
-- permanent table - fail-safe period of 7 days, contact Snowflake team
CREATE TABLE TASTY_BYTES.RAW_POS.TRUCK_PERMANENT
    CLONE TASTY_BYTES.RAW_POS.TRUCK;

-- tranisent table - no fail-safe period
CREATE TRANSIENT TABLE TASTY_BYTES.RAW_POS.TRUCK_TRANSIENT 
    CLONE TASTY_BYTES.RAW_POS.TRUCK;

-- temporary table - no fail-safe period
CREATE TEMPORARY TABLE TASTY_BYTES.RAW_POS.TRUCK_TEMPORARY
    CLONE TASTY_BYTES.RAW_POS.TRUCK;

------ Retention periods ------
-- permanent table - can be up to 90 days
 ALTER TABLE TASTY_BYTES.RAW_POS.TRUCK_PERMANENT SET DATA_RETENTION_TIME_IN_DAYS = 90;

-- tranisent table - can be between 0 and 1 day - can be reduced to save storage
ALTER TABLE TASTY_BYTES.RAW_POS.TRUCK_TRANSIENT SET DATA_RETENTION_TIME_IN_DAYS = 0;

-- temporary table - can be between 0 and 1 day- can be reduced to save storage;
ALTER TABLE TASTY_BYTES.RAW_POS.TRUCK_TEMPORARY SET DATA_RETENTION_TIME_IN_DAYS = 0;

------------------------------------------------------------------------------------------------------------------------------------------------
SHOW TABLES LIKE 'TRUCK%'