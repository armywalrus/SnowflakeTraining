##### Snowpark ML Modeling #####
# You can use Snowpark ML Modeling APIs ​for pre-processing data, feature engineering, ​and training models inside Snowflake
# You don't need to be ​moving data in and out of Snowflake to do ML. 
# For common ​Scikit-learn feature engineering and ​pre-processing functions or hyperparameter ​tuning in model training, ​Snowflake executes them in a distributed way

# In terminal, install the required packages:
# py -m pip install snowflake-ml-python

# Import dependencies
import os
from dotenv import load_dotenv

from snowflake.snowpark import Session, DataFrame
from snowflake.snowpark.functions import col

from snowflake.ml.modeling.preprocessing import StandardScaler
from snowflake.ml.modeling.impute import SimpleImputer
from snowflake.ml.modeling.pipeline import Pipeline
from snowflake.ml.modeling.xgboost import XGBClassifier
from snowflake.ml.modeling.metrics import accuracy_score


# Connection parameters
# In production, use secrets management rather than environment variables

load_dotenv()

connection_params = {
    "account":   os.environ["SNOWFLAKE_ACCOUNT"],
    "user":      os.environ["SNOWFLAKE_USER"],
    "password":  os.environ["SNOWFLAKE_PASSWORD"],
    "role":      "ACCOUNTADMIN",
    "warehouse": "TASTY_DE_TEST",
    "database":  "ML_DEMOS",
    "schema":    "PUBLIC",
    "passcode":  input("Enter your 6-digit MFA code: "),
}

# Establish the Snowpark session
session = Session.builder.configs(connection_params).create()

########################################################################################################################
### Step 1: Download the MAGIC Gamma Telescope dataset from the UCI Machine Learning Repository
## ONLY DO THIS ONCE ##
# and upload it to Snowflake so it can be used to train and evaluate the XGBoost classification model.


# Dataset 1: Import libraries required to download and upload the dataset
import pandas as pd
import io
import urllib.request
import zipfile

# Dataset 2: Download the MAGIC Gamma Telescope dataset from the UCI Machine Learning Repository
url = "https://archive.ics.uci.edu/static/public/159/magic+gamma+telescope.zip"

response = urllib.request.urlopen(url)
zip_file = zipfile.ZipFile(io.BytesIO(response.read()))

# Dataset 3: Read the dataset from the downloaded ZIP file into a Pandas DataFrame
df = pd.read_csv(
    zip_file.open("magic04.data"),
    header=None
)

# Dataset 4: Assign column names to the dataset
# The CLASS column contains the target category used for classification
df.columns = [
    "FLENGTH",
    "FWIDTH",
    "FSIZE",
    "FCONC",
    "FCONC1",
    "FASYM",
    "FM3LONG",
    "FM3TRANS",
    "FALPHA",
    "FDIST",
    "CLASS"
]

# Dataset 5: Create a database and schema in Snowflake if they do not already exist
session.sql("CREATE DATABASE IF NOT EXISTS ML_DEMOS").collect()
session.sql("CREATE SCHEMA IF NOT EXISTS ML_DEMOS.PUBLIC").collect()

# Dataset 6: Upload the Pandas DataFrame to Snowflake
# Creates the GAMMA_TELESCOPE_DATASET table automatically
# Overwrites the table if it already exists

session.write_pandas(
    df,
    table_name="GAMMA_TELESCOPE_DATASET",
    database="ML_DEMOS",
    schema="PUBLIC",
    auto_create_table=True,
    overwrite=True
)

########################################################################################################################
### Step 2: Create train and test dataframes

all_data = session.sql("""
    SELECT *,
           IFF(CLASS = 'g', 1.0, 0.0) AS LABEL
    FROM ML_DEMOS.PUBLIC.GAMMA_TELESCOPE_DATASET
""").drop("CLASS") # This preserves the numeric LABEL column for classification while removing the original text CLASS column from the model inputs.

train_data, test_data = all_data.random_split(
    weights=[0.9, 0.1],
    seed=0
)


### Step 3: Construct training pipeline with preprocessing and modeling steps

FEATURE_COLS = [c for c in train_data.columns if c != "LABEL"]
LABEL_COLS = ["LABEL"]

pipeline = Pipeline(steps=[
    ("impute", SimpleImputer(
        input_cols=FEATURE_COLS,
        output_cols=FEATURE_COLS
    )),
    ("scaler", StandardScaler(
        input_cols=FEATURE_COLS,
        output_cols=FEATURE_COLS
    )),
    ("model", XGBClassifier(
        input_cols=FEATURE_COLS,
        label_cols=LABEL_COLS
    ))
])


### Step 4: Train the model

pipeline.fit(train_data)

# Snowflake ML is telling you:
# - Your training dataset contains 17,114 rows.
# - It uses the first 100 rows to determine the model's input columns, output column, and data types.
# - It repeats this warning for multiple pipeline steps.
# You don't need to change anything if the pipeline is running successfully and those first 100 rows accurately represent the data types in the full dataset.


### Step 5: Evaluate the model

# using training versus etsting data
predict_on_training_data = pipeline.predict(train_data)

training_accuracy = accuracy_score(
    df=predict_on_training_data,
    y_true_col_names=["LABEL"],
    y_pred_col_names=["OUTPUT_LABEL"]
)

predict_on_test_data = pipeline.predict(test_data)

eval_accuracy = accuracy_score(
    df=predict_on_test_data,
    y_true_col_names=["LABEL"],
    y_pred_col_names=["OUTPUT_LABEL"]
)

print(
    f"Training accuracy: {training_accuracy:.2%} "
    f"\nEval accuracy: {eval_accuracy:.2%}"
)
# using confusion amtrix for more details
from snowflake.ml.modeling.metrics import confusion_matrix

cm = confusion_matrix(
    df=predict_on_test_data,
    y_true_col_name="LABEL",
    y_pred_col_name="OUTPUT_LABEL"
)

print("\nTest prediction results:")
print(f"Correct predictions: {cm[0, 0] + cm[1, 1]:.0f}")
print(f"Incorrect predictions: {cm[0, 1] + cm[1, 0]:.0f}")
print(f"Overall accuracy: {(cm[0, 0] + cm[1, 1]) / cm.sum():.2%}")
print(f"Actual class 0 predicted correctly: {cm[0, 0]:.0f}")
print(f"Actual class 0 predicted incorrectly: {cm[0, 1]:.0f}")
print(f"Actual class 1 predicted incorrectly: {cm[1, 0]:.0f}")
print(f"Actual class 1 predicted correctly: {cm[1, 1]:.0f}")

# Calculate the percentage of each actual class correctly identified
class_0_accuracy = cm[0, 0] / (cm[0, 0] + cm[0, 1])
class_1_accuracy = cm[1, 1] / (cm[1, 0] + cm[1, 1])

# Display results and interpretation
print("\nWhat these results mean:")
print(f"The model correctly identifies {class_0_accuracy:.1%} of actual hadron events.")
print(f"The model incorrectly classifies {1 - class_0_accuracy:.1%} of actual hadron events as gamma.")

print(f"The model correctly identifies {class_1_accuracy:.1%} of actual gamma events.")
print(f"The model incorrectly classifies {1 - class_1_accuracy:.1%} of actual gamma events as hadrons.")

if class_0_accuracy < class_1_accuracy:
    print("\nThe model has more difficulty identifying hadron events.")
elif class_1_accuracy < class_0_accuracy:
    print("\nThe model has more difficulty identifying gamma events.")
else:
    print("\nThe model identifies both classes equally well.")