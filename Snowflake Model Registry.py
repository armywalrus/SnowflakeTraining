##### Snowpark Model Registry #####
# The Snowflake model registry helps with model management, ​which is the ability to easily track ​versioned model artifacts and metadata.
# It lets ​you manage and execute models in ​Snowflake regardless of origin
#  ​It can handle models built with ​the Snowpark modeling APIs, ​but also models built externally ​with tools from Cloud providers like SageMaker, ​Azure ML, and VertexAI, 
    # ​and even LLMs from Hugging Face

#  Here we're creating a Scikit-learn model, ​training it, and then using ​registry.log_model to store it in the model registry


# In terminal, install the required packages:
# py -m pip install scikit-learn

# Import dependencies
import os
from dotenv import load_dotenv

from snowflake.snowpark import Session
from snowflake.ml.registry import Registry

from sklearn import datasets, ensemble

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

# Initialize the Snowflake Model Registry
registry = Registry(session=session)

# Train and log the scikit-learn model
iris_X, iris_y = datasets.load_iris(return_X_y=True, as_frame=True)
model = ensemble.RandomForestClassifier(random_state=42)
model.fit(iris_X, iris_y)

model_ref = registry.log_model(
    model,
    model_name="RandomForestClassifier",
    version_name="v2",
    sample_input_data=iris_X,
    options={
        "method_options": {
            "predict": {"case_sensitive": True},
            "predict_proba": {"case_sensitive": True},
            "predict_log_proba": {"case_sensitive": True},
        }
    },
)

# Run inference on Snowflake
predictions = model_ref.run(iris_X[-10:], function_name='"predict_proba"')
print(predictions)

# model = registry.get_model("RandomForestClassifier")
# model.delete_version("v2")


# This code runs a trained machine learning model stored in Snowflake to generate class probability predictions for the last 10 rows of the Iris dataset.

# What the Code Does

# • model_ref.run(...): Executes the deployed model remotely inside Snowflake's compute environment rather than on your local machine.
# • iris_X[-10:]: Slices the dataset to pass only the last 10 rows (samples) into the model for inference.
# • function_name='"predict_proba"': Tells the model to output the predicted probability for each possible category instead of just picking a single winning label. (Notice the double quotes inside single quotes—Snowflake requires case-sensitive method names to be double-quoted).

# How to Read the Output

# The output is a DataFrame where each row (0–9) corresponds to one of the 10 flowers tested, and each column represents one of the three Iris species:
# • output_feature_0: Probability of Class 0 (Setosa)
# • output_feature_1: Probability of Class 1 (Versicolor)
# • output_feature_2: Probability of Class 2 (Virginica)
# For example, in row 1, the model is 98% confident (0.98) the flower is Class 2, 2% confident (0.02) it is Class 1, and 0% confident (0.0) it is Class 0.

# What It Is Used For

# • Verifying Deployment: Quickly testing that a model registered in the Snowflake Model Registry works end-to-end on real data.
# • Confidence Thresholding: In production, predict_proba is used when you need to know how sure the model is—for example, flagging predictions below 80% confidence for human review rather than blindly trusting a hard predict label.
