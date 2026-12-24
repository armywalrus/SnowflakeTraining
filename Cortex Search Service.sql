-- Create a Cortex Search Service for full-text semantic search over menu items
-- ON menu_item_name: the column to index for search
-- TARGET_LAG: how fresh the index should be (refreshes within 1 hour of source changes)
-- The AS query defines which columns are indexed adn resturned in search results
CREATE OR REPLACE CORTEX SEARCH SERVICE TASTY_BYTES.ANALYTICS.TASTY_BYTES_MENU_SEARCH
    ON menu_item_name
    WAREHOUSE = COMPUTE_WH
    TARGET_LAG = '1 hour'
AS
SELECT menu_item_name, truck_brand_name, item_category
FROM TASTY_BYTES.RAW_POS.MENU;