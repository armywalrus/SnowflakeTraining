------------------------------------------------------------------------------------
------------------------- Role-Based Access Control (RBAC) -------------------------
------------------------------------------------------------------------------------

-- Let's start by using the role account admin for classroom practcies onl --  ​a sloppy, even risky practice, used here for simplicity
USE ROLE accountadmin;

-- Create role with description
CREATE ROLE tasty_de
COMMENT = 'Created when learning RBAC as a test role.';

-- View the role you just made
SHOW ROLES
->> SELECT * FROM $1 -- uses pipe operator because LAST_QUERY_ID() is unreliable in VS Code
    WHERE "name" ILIKE ANY '%tasty_de%';

-- view permissions granted to your new role
SHOW GRANTS TO ROLE tasty_de; --(none yet assigned, returns null)

-- view permissions granted to accountadmin role
SHOW GRANTS TO ROLE accountadmin;

-- grant the new role to user
GRANT ROLE tasty_de TO USER CHRISTINAWAYCOTT;

-- Switch to new role
USE ROLE tasty_de;

-- test the role -- won't work, no privileges have been assigned
CREATE WAREHOUSE tasty_de_test;
-- SQL access control error: (expected)
-- Insufficient privileges to operate on account 'QT93134'. 
-- Your primary role TASTY_DE must have CREATE WAREHOUSE granted on ACCOUNT QT93134.

-- switch back to accountadmin role to confer privileges onto the new role
USE ROLE accountadmin;

-- confer CREATE WAREHOUSE privilege onto the new role
GRANT CREATE WAREHOUSE ON ACCOUNT TO ROLE tasty_de;

-- view privileges again
SHOW GRANTS TO ROLE tasty_de;

-- switch back to new role
USE ROLE tasty_de;

-- Create warehouse using new role with newlu granted CREATE WAREGOUSSE privilege
CREATE WAREHOUSE tasty_de_test;

-- View  new warehouse
SHOW WAREHOUSES
->> SELECT * FROM $1 -- uses pipe operator because LAST_QUERY_ID() is unreliable in VS Code
    WHERE "name" ILIKE ANY '%tasty_de_test%';

-- View roles
SHOW ROLES;

-- Compare other built-in roles -- "six" total per course, may have changed
SHOW GRANTS TO ROLE securityadmin;

SHOW GRANTS TO ROLE useradmin;

SHOW GRANTS TO ROLE sysadmin;

SHOW GRANTS TO ROLE public;

-- Not going to cover Org Admin ​here as it's a role that can span multiple accounts,
--  and it's unlikely you'll run into it in the wild.
SHOW GRANTS TO ROLE orgadmin;

-- Not covered in the course but shows when using SHOW ROLES command
SHOW GRANTS TO ROLE snowflake_learning_role;