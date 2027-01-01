
SELECT SYSTEM$VALIDATE_STORAGE_INTEGRATION('MY_S3_INT', 's3://snowflake-training-christina-waycott/', 'test.csv', 'list');

SELECT query_id,
       CONVERT_TIMEZONE('UTC', start_time) AS start_time_utc,
       execution_status,
       query_text
FROM TABLE(S3_DB.INFORMATION_SCHEMA.QUERY_HISTORY_BY_USER(RESULT_LIMIT => 10000))
WHERE query_text ILIKE '%SYSTEM$VALIDATE_STORAGE_INTEGRATION(''MY_S3_INT''%'
  AND query_text NOT ILIKE '%QUERY_HISTORY%'
ORDER BY start_time DESC
LIMIT 5;

aws iam get-role --role-name snowflake_s3_role
{
    "Role": {
        "Path": "/",
        "RoleName": "snowflake_s3_role",
        "RoleId": "AROA2OKNNTEE73FLRKNQF",
        "Arn": "arn:aws:iam::717958781193:role/snowflake_s3_role",
        "CreateDate": "2026-12-20T21:11:52+00:00",
        "AssumeRolePolicyDocument": {
            "Version": "2012-10-17",
            "Statement": [
                {
                    "Sid": "",
                    "Effect": "Allow",
                    "Principal": {
                        "AWS": "arn:aws:iam::445617516760:user/q8372000-s"
                    },
                    "Action": "sts:AssumeRole",
                    "Condition": {
                        "StringEquals": {
                            "sts:ExternalId": "QT93134_SFCRole=5_petYTKC7iXX7cpAm9h10utAp740="
                        }
                    }
                }
            ]
        },
        "Description": "for snowflake training",
        "MaxSessionDuration": 3600,
        "MaxSigninSessionDuration": 3600,
        "RoleLastUsed": {}
    }
}