# in terminal: > py -m pip install snowflake-snowpark-python
#print("hi world")

# Connection parameters
# In production, use secrets management rather than environment variables
import os
from dotenv import load_dotenv
from snowflake.snowpark import Session
from snowflake.snowpark.functions import col

load_dotenv()
    
connection_params = {
    "account":   os.environ["SNOWFLAKE_ACCOUNT"],
    "user":      os.environ["SNOWFLAKE_USER"],
    "password":  os.environ["SNOWFLAKE_PASSWORD"],
    "role":      "ACCOUNTADMIN",
    "warehouse": "TASTY_DE_TEST",
    "database":  "TASTY_BYTES",
    "schema":    "analytics",
    "passcode":  input("Enter your 6-digit MFA code: "),
}

# Establish the Snowpark session
session = Session.builder.configs(connection_params).create()

# Reference the menu table as a Snowpark DataFrame
df = session.table("TASTY_BYTES_SAMPLE_DATA.RAW_POS.MENU")

# Filter for a specific truck brand and display results
df.filter(col("TRUCK_BRAND_NAME") == "Freezing Point").show()