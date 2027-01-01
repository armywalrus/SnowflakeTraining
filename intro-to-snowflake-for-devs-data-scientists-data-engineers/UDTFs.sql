
-------------------------------- User Defined Table Functions ---------------------------------
-- Find all menu items above ​a certain price that we ​specify when we call the function
USE DATABASE TASTY_BYTES; -- Functions are stored in a database so we must declare a database. -- We can declare a schema but if we don't, the default is PUBLIC.
CREATE FUNCTION MENU_PRICES_ABOVE (price_floor NUMBER) 
    RETURNS TABLE (
        item VARCHAR,
        price NUMBER
    )
    COMMENT = 'Finds all menu items above a certain given price as a test UDFT.' -- description
    AS
    $$
        SELECT 
            MENU_ITEM_NAME,
            SALE_PRICE_USD
        FROM TASTY_BYTES.RAW_POS.MENU
        WHERE SALE_PRICE_USD > price_floor 
        ORDER BY 2 DESC
    $$
    ;
----------------------------------------------------------------------------------------
SHOW FUNCTIONS LIKE 'MENU_PRICES_ABOVE';
----------------------------------------------------------------------------------------
-- To run, we put the UDTF in the FROM statement, and wrap the UDTF call in the table function 'TABLE'
-- Gives us all menu items ​with a price above $15.
SELECT * FROM TABLE(MENU_PRICES_ABOVE(15))
WHERE item ILIKE '%CHICKEN%'; -- use WHERE clause to specify that we only ​want menu items with the word chicken in the name



--------------------------------- Using Python Function: --------------------------------
USE DATABASE TASTY_BYTES; -- Functions are stored in a database so we must declare a database. -- We can declare a schema but if we don't, the default is PUBLIC.
CREATE OR REPLACE FUNCTION extract_menu_ingredients( 
    brand VARCHAR,
    item_name VARCHAR,
    health_metrics VARIANT
)
    RETURNS TABLE (
        brand VARCHAR,
        item_name VARCHAR,
        ingredient VARCHAR
    )
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.12'
    HANDLER = 'IngredientExtractor'
    COMMENT = 'Extracts ingredients from health_metrics of tasty_bytes.raw_pos.menu using Python in a test UDTF' -- description
    AS 
    $$
class IngredientExtractor:
    def process(self, brand, item_name, health_metrics): 
        if health_metrics and 'menu_item_health_metrics' in health_metrics:
            metrics_list = health_metrics['menu_item_health_metrics']
            if metrics_list and len(metrics_list) > 0:
                ingredients = metrics_list[0].get('ingredients', [])
                for item in ingredients:
                    yield (brand, item_name, str(item))
    $$
    ;

----------------------------------------------------------------------------------------
--select MENU_ITEM_HEALTH_METRICS_OBJ from TASTY_BYTES.RAW_POS.menu;
SELECT 
    funct.brand,
    funct.item_name,
    funct.ingredient
FROM TASTY_BYTES.RAW_POS.MENU menu,
TABLE(extract_menu_ingredients( -- the function call is wrapped in the Snowflake TABLE function
    menu.truck_brand_name, -- col 1 corresponds to 'brand' and is qwueried from TASTY_BYTES.RAW_POS.MENU
    menu.menu_item_name,    -- col 2 corresponds to 'item_name' and is qwueried from TASTY_BYTES.RAW_POS.MENU
    menu.menu_item_health_metrics_obj -- col 3 corresponds to 'health_metrics' and is qwueried from TASTY_BYTES.RAW_POS.MENU
)) funct  -- given a 
LIMIT 20;

----------------------------------------------------------------------------------------
------------------------------------- Line by Line -------------------------------------
------ 1. class IngredientExtractor:
--  Snowflake requires UDTF handlers to be a class with a process method. 
--  Snowflake calls process once for every input row you feed the function.
------ 2. def process(self, brand, item_name, health_metrics): 
-- The parameters (brand, item_name, health_metrics)
--  These are the column values for the current row. 
------ 3. if health_metrics and 'menu_item_health_metrics' in health_metrics:
--  This is a common guard pattern. 
--       The and short-circuits, so if health_metrics is None, Python never evaluates the in check
--  It is the same as asking: 
--      Is there any data in health_metrics? -- Checks to see if the value is null (avoids an ''argument of type 'NoneType' is not iterable'' error.
--      Does that data have a key called menu_item_health_metrics? Checks the key exists (avoids a KeyError).
------ 4. metrics_list = health_metrics['menu_item_health_metrics']
-- Looks up KEY 1 in DICT 1 and returns VALUE 1, the list which contains {dict a}. 
------ 5. if metrics_list and len(metrics_list) > 0:
--  This is a common guard pattern. Avoids "# IndexError: list index out of range"
--      It asks: "Does this list actually have something in it?"
--      It matters because the key 'menu_item_health_metrics' can exist, while its value is None, 
--          or an empty list []. 
--      For example:
--          {"menu_item_health_metrics": []} passes the earlier check (the key exists)
--          There is no item 0 in an empty list so metrics_list[0] would crash
------ 6. metrics_list[0].get('ingredients', []) 
-- This looks up the key ingredients in that dictionary and returns its value, 
--  the list of strings ["bread", "turkey", "lettuce"].
    ------ 6a. metrics_list[0] -- lists use position values to retrieve items -- asking for the 1st item in the list
    -- Takes item 0 of that list, which is dict a, {"ingredients": [...]}
    --  The Key to dict a is "Ingredients" and the value is a list which stores the food items.
    ------ 6b. .get('ingredients', [])  -- dictionaries use keys to retrieve items. this is asking for the value for the named key.
    -- Looks up key1 in dict a. Returns ["Lemons", "Sugar", "Water"].
    -- Built-in error handling
        -- metrics_list[0]['ingredients'] # works, but raises KeyError if the key is missing
        -- metrics_list[0].get('ingredients', [])  # returns an empty list [] if the key is missing
--          The second argument, [], is the default returned when the key doesn't exist. 
--              That matters here because the next line is "for item in ingredients:". 
--              If ingredients were missing and you got None, the loop would crash. 
--              With the default [], the loop just runs zero times and yields nothing.
------ 7. for item in ingredients:
--  For loop. it goes through the items in the list for each row.

------ 8.  yield (brand, item_name, str(item))
-- A normal function uses return to send back one value. 
-- yield lets you emit multiple outputs from a single call. 
-- Each yield becomes one row in the result table.
-- Each time the loop runs, yield sends one row back to Snowflake. 
-- The row is a tuple of three values:
--      brand: the same value from the input row
--      item_name: the same value from the input row
--      str(item): the current ingredient, converted to a string
-- These three values must match the columns in your RETURNS TABLE (...), 
--  in the same order and count.
-- What happens with an example
    -- Input row: 
    --      brand = "Lemonade Co", 
    --      item_name = "Classic Lemonade", 
    --      ingredients = ["Lemons", "Sugar", "Water"].
    -- Output rows:
        -- [brand]      [item_name]         [ingredient]
        -- Lemonade Co  Classic Lemonade    Lemons
        -- Lemonade Co  Classic Lemonade    Sugar
        -- Lemonade Co  Classic Lemonade    Water


----------------------------------------------------------------------------------------
--  The [menu_item_health_metrics_obj] column is a VARIANT type that stores JSON data. 
--  When Snowflake passes that column into the Python function, it automatically converts the JSON object
--      into a Python dictionary named health_metrics.
--     it holds a dictionary of dictionaries.
-- health_metrics                                      # dict
-- health_metrics['menu_item_health_metrics']          # list
-- health_metrics['menu_item_health_metrics'][0]       # dict  <- the first item in the list
-- health_metrics['menu_item_health_metrics'][0]['ingredients'] <- Looks up  the value of the named key1 in dict a, a list of strings


-- Ingredients are found in a list, nested inside a dictionary, inside another dictionary.
-- {                                      <- DICT 1 (outer)
--   "menu_item_health_metrics":            <- KEY 1 of DICT 1
--   [                                      <- VALUE1 of DICT 1 = a LIST
--     {                                        <- item 0 of the list = dict a (inner)
--       "ingredients":                             <- key1 of dict a
--         ["Lemons","Sugar","Water"],                  <- value of dict a = a list of strings
--       "is_dairy_free_flag": "Y",                 <- key2 of dict a: value (string)
--       "is_gluten_free_flag": "Y",                <- key3 of dict a: value (string)
--       "is_healthy_flag": "N",                    <- key4 of dict a: value (string)
--       "is_nut_free_flag": "Y"                    <- key5 of dict a: value (string)
--     }
--   ],
--   "menu_item_id": 10                     <- KEY2 : VALUE2 of dict 1 (a number)
-- }
-- 'menu_item_health_metrics' is the first key in the health_metrics dictionary. 'ingredients is the value.'
-- 'ingredients is also a key in a key/value pair. The value is a list. the list stores the ingredient values.
