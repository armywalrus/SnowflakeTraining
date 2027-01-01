SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-7b', 'What are three reasons Snowflake is positioned to become the go-to data platform?');

-- NO LONGER IN USE
SELECT SNOWFLAKE.CORTEX.SUMMARIZE(SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-7b', 'What are three reasons Snowflake is positioned to become the go-to data platform?'));

-- SUMMARIZE is Deprecated and will be removed. Instead, use:
SELECT SNOWFLAKE.CORTEX.AI_COMPLETE(
  'llama3.1-8b',
  CONCAT('Sumarrize why this food is tasty: ', menu_item_name)
) FROM TASTY_BYTES.RAW_POS.MENU LIMIT 5;

SELECT SNOWFLAKE.CORTEX.AI_COMPLETE(
  'llama3.1-8b',
  CONCAT('Summarize the following text in two sentences: ', my_text_column)
) FROM my_table;

SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-7b', 
        CONCAT('Tell me why this food is tasty: ', menu_item_name)
) FROM TASTY_BYTES.RAW_POS.MENU LIMIT 5;

-- the input we fed into complete above:
SELECT
    CONCAT('Tell me why this food is tasty: ', menu_item_name) 
FROM TASTY_BYTES.RAW_POS.MENU LIMIT 5;


SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-7b', -- the model you want to use
    [
        {'role': 'system',
         'content': 'Analyze this Snowflake review and determine the overall sentiment. Answer with just \"Positive\", \"Negative\", or \"Neutral\"' },
        {'role': 'user',
         'content': 'I love Snowflake because it is so simple to use.'}
    ], -- the array with the prompt history, and your new prompt
    {} -- An empty object of options (we're not specify additional options here)
) AS response;

SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-7b', -- the model you want to use
    [
        {'role': 'system',
         'content': 'Analyze this Snowflake review and determine the overall sentiment. Answer with just \"Positive\", \"Negative\", or \"Neutral\"' },
        {'role': 'user',
         'content': 'I love Snowflake because it is so simple to use.'},
         {'role': 'assistant',
         'content': 'Positive. The review expresses a positive sentiment towards Snowflake, stating that the user loves it and finds it simple to use.'},
         {'role': 'user',
         'content': 'Based on other information you know about Snowflake, explain why the reviewer might feel the way they do.'}
    ], -- the array with the prompt history, and your new prompt
    {} -- An empty object of options (we're not specify additional options here)
) AS response;


-- Additional COMPLETE parameters
-- AI_COMPLETE now supports parameters beyond model name and prompt. Three are worth noting:
-- • temperature controls the determinism of the output. A value of 0 produces consistent, repeatable responses. Higher values introduce more variation.
-- • guardrails enables Snowflake's built-in content safety filtering on the model's response.
-- • response_format allows the model to return structured JSON output, which is useful when the response needs to be parsed programmatically.
-- Additional Cortex functions