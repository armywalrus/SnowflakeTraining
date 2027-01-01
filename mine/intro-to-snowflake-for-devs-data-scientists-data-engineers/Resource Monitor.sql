-- Two different kinds of resource monitors: 
-- 	• account-level monitors 
-- 		○ Guardrails on total credit consumption across ALL warehouses in the account
-- 		○ You can only have one
-- 	• warehouse-level monitors
--      ○ Specific to a particular warehouse
-
----- Warehouse level ------
 CREATE RESOURCE MONITOR tasty_test_rm
 WITH
    CREDIT_QUOTA = 20 -- 20 credits
    FREQUENCY = DAILY  -- reset the monitor daily  (Other options: WEEKLY, MONTHLY, YEARLY, OR NEVER)
    START_TIMESTAMP = IMMEDIATELY -- begin tracking immedaitely -- can also eet a future timestamp as the start time
    TRIGGERS
        ON 50 PERCENT DO NOTIFY -- notify accountadmins at 50%
        ON 80 PERCENT DO NOTIFY -- notify accountadmins at 80%
        ON 100 PERCENT DO SUSPEND -- suspend warehouse at 100% -- lets queries finish
        ON 110 PERCENT DO SUSPEND_IMMEDIATE; -- suspend warehouse and cancel all queries at 110%

SHOW RESOURCE MONITORS;

SHOW WAREHOUSES;

ALTER WAREHOUSE WAREHOUSE_DASH SET RESOURCE_MONITOR = tasty_test_rm;

SHOW RESOURCE MONITORS;

-- change the resource monitor
ALTER RESOURCE MONITOR tasty_test_rm
    SET CREDIT_QUOTA = 30;

SHOW RESOURCE MONITORS;
-- drop resource monitor
DROP RESOURCE MONITOR tasty_test_rm;

SHOW RESOURCE MONITORS;

------ Account-level ------
-- set role
USE ROLE ACCOUNTADMIN;

-- remove resource monitor if needed
ALTER ACCOUNT UNSET RESOURCE_MONITOR;
SHOW RESOURCE MONITORS;

-- find your current account name
SELECT CURRENT_ACCOUNT_NAME();

-- example
CREATE RESOURCE MONITOR second_resource_monitor
WITH 
    CREDIT_QUOTA = 20 -- 20 credits
    
    FREQUENCY = DAILY  -- reset the monitor daily  (Other options: WEEKLY, MONTHLY, YEARLY, OR NEVER)
    START_TIMESTAMP = IMMEDIATELY -- begin tracking immedaitely -- can also eet a future timestamp as the start time
    TRIGGERS
        ON 80 PERCENT DO NOTIFY -- notify accountadmins at 80%
        ON 100 PERCENT DO SUSPEND -- suspend warehouse at 100% -- lets queries finish
        ON 110 PERCENT DO SUSPEND_IMMEDIATE; -- suspend warehouse and cancel all queries at 110%

ALTER ACCOUNT SET RESOURCE_MONITOR = second_resource_monitor;


