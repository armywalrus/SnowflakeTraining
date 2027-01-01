
# ============================================================
# 1. IMPORT PYTHON PACKAGES
# ============================================================

import pandas as pd
import streamlit as st
from snowflake.snowpark.context import get_active_session
import altair as alt


# ============================================================
# 2. CONNECT TO THE ACTIVE SNOWFLAKE SESSION
# ============================================================

# Get the active Snowflake session to run SQL queries.
session = get_active_session()


# ============================================================
# 3. CREATE THE STREAMLIT APP HEADER
# ============================================================

# Display the app title.
st.title(":snowflake: Tasty Bytes Streamlit App :snowflake:")

# Display introductory information about Tasty Bytes.
st.write(
    """
    Tasty Bytes is a fictitious, global food truck network, that is on a mission to serve unique food
    options with high quality items in a safe, convenient and cost effective way. In order to drive forward
    on their mission, Tasty Bytes is beginning to leverage the Snowflake Data Cloud.
    """
)

# Add a horizontal divider below the introduction.
st.divider()


# ============================================================
# 4. RETRIEVE SALES DATA FOR SELECTED CITIES AND YEARS
# ============================================================

@st.cache_data
def get_city_sales_data(city_names: list, start_year: int = 2020, end_year: int = 2023):

    # Build a SQL query using the selected cities and year range.
    sql = f"""
        SELECT
            date,
            primary_city,
            SUM(order_total) AS sum_orders
        FROM TASTY_BYTES.ANALYTICS.ORDERS_V
        WHERE primary_city IN ({city_names})
            AND YEAR(date) BETWEEN ({start_year}) AND ({end_year})
        GROUP BY date, primary_city
        ORDER BY date DESC
    """

    # Execute the SQL query in Snowflake.
    # Convert the Snowpark DataFrame into a pandas DataFrame
    # for use with Streamlit and Altair.

    sales_data = session.sql(sql).to_pandas()

    # Return the query results and the SQL statement.
    # The results are used for the chart and raw data tab.
    # The SQL statement is displayed in the SQL Query tab.

    return sales_data, sql


# ============================================================
# 5. RETRIEVE THE AVAILABLE CITIES
# ============================================================

@st.cache_data
def get_unique_cities():

    # Retrieve a distinct list of cities from the orders view.
    # DISTINCT prevents duplicate city names from appearing
    # in the multiselect filter.

    sql = """
        SELECT DISTINCT primary_city
        FROM TASTY_BYTES.ANALYTICS.ORDERS_V
        ORDER BY primary_city
    """

    # Execute the query and convert the results to pandas.
    cities = session.sql(sql).to_pandas()

    # Return the available city names.
    return cities


# ============================================================
# 6. CREATE THE SALES CHART
# ============================================================

def get_city_sales_chart(sales_data: pd.DataFrame):

    # Convert sales amounts to numeric values for charting.
    sales_data["SUM_ORDERS"] = pd.to_numeric(sales_data["SUM_ORDERS"])

    # Convert dates to datetime format for the time axis.
    sales_data["DATE"] = pd.to_datetime(sales_data["DATE"])

    # Create a line chart using the sales data.
    chart = (
        alt.Chart(sales_data)
        # Create a line without individual point markers.
        # Enable tooltips when hovering over the chart.
        .mark_line(point=False, tooltip=True)
        .encode(
            # Display dates along the horizontal axis.
            alt.X("DATE", title="Date"),

            # Display total sales along the vertical axis.
            alt.Y("SUM_ORDERS", title="Total Orders Sum USD"),

            # Assign a different line color to each city.
            color="PRIMARY_CITY",
        )
    )

    # Return the completed chart.
    return chart


# ============================================================
# 7. FORMAT THE SQL QUERY FOR DISPLAY
# ============================================================

def format_sql(sql):

    # Remove extra indentation to make the SQL easier to read.
    return sql.replace("\n        ", "\n")


# ============================================================
# 8. CREATE TWO COLUMNS FOR THE APP FILTERS
# ============================================================

# Create two side-by-side columns.
# The first column contains the date filter.
# The second column contains the city filter.

first_col, second_col = st.columns(2, gap="large")


# ============================================================
# 9. CREATE THE DATE RANGE FILTER
# ============================================================

with first_col:

    # Allow users to select the beginning and ending years.
    # The available years are 2020 through 2023.
    # The initial selection includes the entire date range.

    start_year, end_year = st.select_slider(
        "Select date range you want to filter the chart on below:",
        options=range(2020, 2024),
        value=(2020, 2023),
    )


# ============================================================
# 10. CREATE THE CITY MULTISELECT FILTER
# ============================================================

with second_col:

    # Retrieve available cities from Snowflake.
    # Convert the PRIMARY_CITY column into a Python list
    # for use as the multiselect options.

    available_cities = get_unique_cities()["PRIMARY_CITY"].tolist()

    # Set San Mateo as the default only if it exists
    # in the available city list.
    # Otherwise, start with no city selected.

    default_city = ["San Mateo"] if "San Mateo" in available_cities else []

    # Allow users to select one or multiple cities.

    selected_city = st.multiselect(
        label="Select cities below that you want added to the chart below:",
        options=available_cities,
        default=default_city,
    )


# ============================================================
# 11. FORMAT THE SELECTED CITIES FOR THE SQL QUERY
# ============================================================

# Check whether the user selected any cities.

if len(selected_city) == 0:

    # If no cities are selected, use an empty string.
    # The SQL IN condition will then return no matching cities.

    city_selection = ""

else:

    # Keep the selected city names in a list.
    city_selection = selected_city


# Convert the Python list into a SQL-compatible list
# of quoted city names.
#
# Example:
# ["San Mateo", "Seattle"]
# becomes:
# 'San Mateo','Seattle'

city_selection_list = (
    ("'" + "','".join(city_selection) + "'")
    if city_selection
    else "''"
)


# ============================================================
# 12. RETRIEVE FILTERED DATA AND CREATE THE CHART
# ============================================================

# Pass the selected cities and years to the sales data function.
# The function returns the query results and the SQL statement.

sales_data, sales_sql = get_city_sales_data(
    city_selection_list,
    start_year,
    end_year
)

# Pass the returned data into the chart function.
# The chart reflects the current filter selections.

sales_fig = get_city_sales_chart(sales_data)


# ============================================================
# 13. CREATE THREE TABS
# ============================================================

# Create separate tabs for the chart, underlying data,
# and SQL query used to retrieve the data.

chart_tab, dataframe_tab, query_tab = st.tabs(
    ["Chart", "Raw Data", "SQL Query"]
)


# ============================================================
# 14. DISPLAY THE SALES CHART
# ============================================================

with chart_tab:

    # Display the Altair line chart.
    # Expand it to fit the available tab width.

    chart_tab.altair_chart(
        sales_fig,
        use_container_width=True
    )


# ============================================================
# 15. DISPLAY THE RAW DATA
# ============================================================

with dataframe_tab:

    # Display the pandas DataFrame containing the SQL results.
    # This allows users to inspect the daily sales records
    # used to create the chart.

    dataframe_tab.dataframe(
        sales_data,
        use_container_width=True
    )


# ============================================================
# 16. DISPLAY THE SQL QUERY
# ============================================================

with query_tab:

    # Display the SQL statement that generated the results.
    # format_sql() removes extra indentation.
    # The "sql" argument enables SQL syntax highlighting.

    query_tab.code(
        format_sql(sales_sql),
        "sql"
    )
