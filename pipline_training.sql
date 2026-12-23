CREATE OR REPLACE STORAGE INTEGRATION my_s3_int
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'S3'
  ENABLED = TRUE
  STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::717958781193:role/snowflake_s3_role' 
  STORAGE_ALLOWED_LOCATIONS = ('s3://snowflake-training-christina-waycott/');
  
  -- Create database
CREATE OR REPLACE DATABASE S3_db;

-- Create table
CREATE OR REPLACE TABLE S3_table(food STRING, taste INT);

-- Use public schema
USE SCHEMA S3_db.public;

-- Create stage
-- instead of user login we pass the stage integration object to it
CREATE OR REPLACE STAGE S3_stage
    url = ('s3://snowflake-training-christina-waycott/')
    storage_integration = my_s3_int;

-- Check the stage was created
SHOW STAGES;


LIST @S3_stage;

SELECT $1, $2 FROM @my_s3_stage;

USE WAREHOUSE COMPUTE_WH;

CREATE PIPE S3_db.public.S3_pipe auto_ingest=TRUE as
    COPY INTO S3_db.public.S3_table
    FROM @S3_db.public.my_s3_stage;

ALTER PIPE S3_db.public.S3_pipe REFRESH;

SELECT * FROM S3_db.public.S3_table;

-- erred off -- skip headers
CREATE OR REPLACE PIPE S3_db.public.S3_pipe AUTO_INGEST = TRUE AS
  COPY INTO S3_db.public.S3_table
  FROM @S3_db.public.my_s3_stage
  FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1);

-- load the file after cretaing the pipe since the file was already sitting there
ALTER PIPE S3_db.public.S3_pipe REFRESH;

-- wait 60 seconds
SELECT * FROM S3_db.public.S3_table;

SHOW PIPES;

DESCRIBE PIPE S3_db.public.S3_pipe;

ALTER PIPE S3_db.public.S3_pipe SET PIPE_EXECUTION_PAUSED = TRUE;

DROP PIPE S3_db.public.S3_pipe;

SHOW PIPES;