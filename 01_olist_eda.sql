USE OlistEcommerce;
GO

-- ==========================================
-- PHASE 1: EXPLORATORY DATA ANALYSIS (LEVEL 1)
-- ==========================================

-- Task 0: Schema & Data Quality Check
SELECT COUNT(DISTINCT order_id) AS Total_order,
       order_status
FROM olist_orders
GROUP BY order_status
ORDER BY Total_order DESC;

SELECT COUNT(*) AS missing_categories
FROM olist_products
WHERE product_category_name IS NULL
   OR TRIM(product_category_name) = '';

SELECT COUNT(*) AS missing_delivery_dates
FROM olist_orders
WHERE order_delivered_customer_date IS NULL
   OR TRIM(order_delivered_customer_date) = '';

-- Task 1: Date Span (Entire Business)
SELECT
    MIN(CAST(order_purchase_timestamp AS DATE)) AS first_order_date,
    MAX(CAST(order_purchase_timestamp AS DATE)) AS last_order_date,
    DATEDIFF(MONTH, MIN(CAST(order_purchase_timestamp AS DATE)), MAX(CAST(order_purchase_timestamp AS DATE))) AS month_span,
    DATEDIFF(YEAR, MIN(CAST(order_purchase_timestamp AS DATE)), MAX(CAST(order_purchase_timestamp AS DATE))) AS year_span
FROM olist_orders;

-- Task 2: Delivery Speed (Delivered Orders Only)
SELECT
    MIN(DATEDIFF(DAY, CAST(order_purchase_timestamp AS DATE), CAST(order_delivered_customer_date AS DATE))) AS Min_Day_span,
    MAX(DATEDIFF(DAY, CAST(order_purchase_timestamp AS DATE), CAST(order_delivered_customer_date AS DATE))) AS Max_Day_span,
    ROUND(AVG(CAST(DATEDIFF(DAY, CAST(order_purchase_timestamp AS DATE), CAST(order_delivered_customer_date AS DATE)) AS FLOAT)), 2) AS Avg_Day_span
FROM olist_orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND TRIM(order_delivered_customer_date) <> '';

-- Task 3: On-Time vs. Late Deliveries
WITH Delivery_Status AS (
    SELECT
        CASE
            WHEN CAST(order_estimated_delivery_date AS DATE) >= CAST(order_delivered_customer_date AS DATE) THEN 'On Time'
            ELSE 'Late'
        END AS Flag
    FROM olist_orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
      AND TRIM(order_delivered_customer_date) <> ''
)
SELECT
    Flag,
    COUNT(*) AS Total_Orders
FROM Delivery_Status
GROUP BY Flag;

-- Task 4: Freight-to-Price Ratio
SELECT
    ROUND(AVG(price), 2) AS Avg_IP,
    ROUND(AVG(freight_value), 2) AS Avg_FV,
    ROUND(SUM(freight_value) * 100.0 / SUM(price), 2) AS OverallFreight_Percentage
FROM olist_order_items;

-- Task 5: High-Value Orders (3+ items AND total value > 500)
SELECT
    order_id,
    COUNT(order_id) AS total_item,
    SUM(price) AS total_price
FROM olist_order_items
GROUP BY order_id
HAVING COUNT(order_id) >= 3
   AND SUM(price) > 500
ORDER BY SUM(price) DESC;

-- Task 6: Product Size Tiers
WITH Product_w AS (
    SELECT
        CASE
            WHEN product_weight_g IS NULL THEN 'Unknown'
            WHEN product_weight_g < 500 THEN 'Light (< 500g)'
            WHEN product_weight_g BETWEEN 500 AND 2000 THEN 'Medium (500g - 2000g)'
            WHEN product_weight_g > 2000 THEN 'Heavy (> 2000g)'
        END AS Weight_Class
    FROM olist_products
)
SELECT
    Weight_Class,
    COUNT(*) AS total_item
FROM Product_w
GROUP BY Weight_Class
ORDER BY total_item DESC;

-- ==========================================
-- LEVEL 2: MEDIUM (JOINS & EXECUTIVE KPIs)
-- ==========================================

-- Task 7: Executive KPI Summary (UNION ALL)
SELECT 'Total Revenue' AS Measure_Name, SUM(price) AS Measure_Value
FROM olist_order_items
UNION ALL
SELECT 'Total Customers', COUNT(DISTINCT customer_unique_id)
FROM olist_customers
UNION ALL
SELECT 'Total Orders', COUNT(DISTINCT order_id)
FROM olist_orders
UNION ALL
SELECT 'Total Items Sold', COUNT(*)
FROM olist_order_items
UNION ALL
SELECT 'Total Freight Cost', SUM(freight_value)
FROM olist_order_items
UNION ALL
SELECT 'Average Item Price', AVG(price)
FROM olist_order_items;

-- Task 8: State-Level Performance
SELECT
    c.customer_state,
    COUNT(DISTINCT c.customer_unique_id) AS total_C,
    COUNT(DISTINCT o.order_id) AS total_orders,
    SUM(oi.price) AS Total_Revenue
FROM olist_customers c
LEFT JOIN olist_orders o
    ON c.customer_id = o.customer_id
LEFT JOIN olist_order_items oi
    ON oi.order_id = o.order_id
GROUP BY c.customer_state
ORDER BY Total_Revenue DESC;

-- Task 9: Category Revenue & Cleanup
SELECT
    COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS category_name,
    COUNT(DISTINCT oi.product_id) AS total_product_sold,
    COUNT(oi.order_item_id) AS total_item_sold,
    SUM(oi.price) AS total_Rev
FROM olist_order_items oi
LEFT JOIN olist_products p
    ON oi.product_id = p.product_id
GROUP BY COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown')
ORDER BY total_Rev DESC;

-- Task 10: Top 10 Cities by Average Order Value (100+ unique orders)
SELECT TOP 10
    c.customer_city,
    COUNT(DISTINCT o.order_id) AS total_order,
    SUM(oi.price) AS Total_Rev,
    ROUND(SUM(oi.price) / COUNT(DISTINCT o.order_id), 2) AS avg_ovalue
FROM olist_customers c
LEFT JOIN olist_orders o
    ON c.customer_id = o.customer_id
LEFT JOIN olist_order_items oi
    ON o.order_id = oi.order_id
GROUP BY c.customer_city
HAVING COUNT(DISTINCT o.order_id) >= 100
ORDER BY avg_ovalue DESC;

-- Task 11: Repeat Buyers Rate
WITH Customer_Orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM olist_customers c
    INNER JOIN olist_orders o
        ON c.customer_id = o.customer_id
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN order_count = 1 THEN 'ONE TIME'
        ELSE 'TWO+ TIMES'
    END AS BUYER_TYPE,
    COUNT(customer_unique_id) AS customer_count,
    ROUND(COUNT(customer_unique_id) * 100.0 / SUM(COUNT(customer_unique_id)) OVER (), 2) AS p_of_c
FROM Customer_Orders
GROUP BY
    CASE
        WHEN order_count = 1 THEN 'ONE TIME'
        ELSE 'TWO+ TIMES'
    END;

-- Task 12: Above-Average Products (Subquery)
SELECT
    oi.product_id,
    COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS category_name,
    ROUND(AVG(COALESCE(oi.price, 0)), 2) AS avg_price
FROM olist_order_items oi
LEFT JOIN olist_products p
    ON oi.product_id = p.product_id
GROUP BY
    oi.product_id,
    COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown')
HAVING AVG(oi.price) > (SELECT AVG(price) FROM olist_order_items)
ORDER BY avg_price DESC;

-- ==========================================
-- LEVEL 3: ADVANCED (WINDOW FUNCTIONS & CTEs)
-- ==========================================

-- Task 13: Monthly Trend (Delivered Orders Only)
SELECT
    DATETRUNC(month, CAST(o.order_purchase_timestamp AS DATE)) AS order_month,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT c.customer_unique_id) AS total_customers,
    SUM(oi.price) AS total_revenue
FROM olist_orders o
INNER JOIN olist_order_items oi
    ON o.order_id = oi.order_id
INNER JOIN olist_customers c
    ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
GROUP BY DATETRUNC(month, CAST(o.order_purchase_timestamp AS DATE))
ORDER BY order_month;

-- Task 14: Cumulative Revenue & 3-Month Moving Average
WITH monthly_stats AS (
    SELECT
        DATETRUNC(month, CAST(o.order_purchase_timestamp AS DATE)) AS order_month,
        SUM(oi.price) AS Total_Revenue
    FROM olist_orders o
    LEFT JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY DATETRUNC(month, CAST(o.order_purchase_timestamp AS DATE))
)
SELECT
    order_month,
    Total_Revenue,
    SUM(Total_Revenue) OVER (ORDER BY order_month) AS running_total,
    AVG(Total_Revenue) OVER (ORDER BY order_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS movingavg3m
FROM monthly_stats
ORDER BY order_month;

-- Task 15: Month-over-Month (MoM) Revenue Growth (LAG)
WITH monthly_stats AS (
    SELECT
        DATETRUNC(month, CAST(o.order_purchase_timestamp AS DATE)) AS order_month,
        SUM(oi.price) AS Total_Revenue
    FROM olist_orders o
    LEFT JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY DATETRUNC(month, CAST(o.order_purchase_timestamp AS DATE))
),
monthly_lag AS (
    SELECT
        order_month,
        Total_Revenue,
        SUM(Total_Revenue) OVER (ORDER BY order_month) AS running_total,
        LAG(Total_Revenue) OVER (ORDER BY order_month) AS Previous_month
    FROM monthly_stats
)
SELECT
    order_month,
    Total_Revenue,
    running_total,
    Previous_month,
    CASE
        WHEN Previous_month IS NULL THEN NULL
        ELSE CONCAT(
            CAST(ROUND((Total_Revenue - Previous_month) * 100.0 / NULLIF(Previous_month, 0), 2) AS DECIMAL(10, 2)),
            '%'
        )
    END AS mom_growth_pct
FROM monthly_lag
ORDER BY order_month;

-- Task 16: Part-to-Whole Category Share
SELECT
    COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS Product_Cat,
    SUM(oi.price) AS Total_Revenue,
    CONCAT(CAST(ROUND(SUM(oi.price) * 100.0 / SUM(SUM(oi.price)) OVER (), 2) AS DECIMAL(10, 2)), '%') AS Percentage_CONT
FROM olist_orders o
LEFT JOIN olist_order_items oi
    ON o.order_id = oi.order_id
LEFT JOIN olist_products p
    ON p.product_id = oi.product_id
WHERE o.order_status = 'delivered'
GROUP BY COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown')
ORDER BY Total_Revenue DESC;

-- Task 17: Top 3 Products per Category (PARTITION BY + DENSE_RANK)
WITH Category_Sales AS (
    SELECT
        p.product_id,
        COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS Product_Cat,
        SUM(oi.price) AS Total_Revenue
    FROM olist_orders o
    LEFT JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    LEFT JOIN olist_products p
        ON p.product_id = oi.product_id
    WHERE o.order_status = 'delivered'
    GROUP BY
        p.product_id,
        COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown')
),
DENSE_RANKK AS (
    SELECT
        product_id,
        Product_Cat,
        Total_Revenue,
        DENSE_RANK() OVER (PARTITION BY Product_Cat ORDER BY Total_Revenue DESC) AS rnk
    FROM Category_Sales
)
SELECT
    Product_Cat,
    product_id,
    Total_Revenue,
    rnk
FROM DENSE_RANKK
WHERE rnk <= 3
ORDER BY Product_Cat, rnk;

-- Task 18: Top 5 & Bottom 5 Categories (Excluding 'Unknown')
WITH Category_Sales AS (
    SELECT
        COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS Product_Cat,
        SUM(oi.price) AS Total_Revenue
    FROM olist_orders o
    LEFT JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    LEFT JOIN olist_products p
        ON p.product_id = oi.product_id
    WHERE o.order_status = 'delivered'
    GROUP BY COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown')
),
Ranked_Categories AS (
    SELECT
        Product_Cat,
        Total_Revenue,
        RANK() OVER (ORDER BY Total_Revenue DESC) AS top_rnk,
        RANK() OVER (ORDER BY Total_Revenue ASC) AS bottom_rnk
    FROM Category_Sales
    WHERE Product_Cat <> 'Unknown'
)
SELECT
    Product_Cat,
    Total_Revenue,
    CASE
        WHEN top_rnk <= 5 THEN top_rnk
        ELSE bottom_rnk
    END AS rnk
FROM Ranked_Categories
WHERE top_rnk <= 5 OR bottom_rnk <= 5
ORDER BY Total_Revenue DESC;

-- Task 19: Customer Segmentation (CASE WHEN + CTEs) 
WITH Customer_Stats AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders,
        SUM(oi.price) AS total_spend
    FROM olist_orders o
    LEFT JOIN olist_customers c
        ON o.customer_id = c.customer_id
    LEFT JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
Customer_Segments AS (
    SELECT
        customer_unique_id,
        total_orders,
        total_spend,
        CASE
            WHEN total_spend >= 1000 OR total_orders >= 3 THEN 'VIP'
            WHEN total_spend >= 300 AND total_spend < 1000 AND total_orders < 3 THEN 'Regular'
            ELSE 'One-Time / Low Spend'
        END AS segment
    FROM Customer_Stats
)
SELECT
    segment,
    COUNT(customer_unique_id) AS customer_count,
    SUM(total_spend) AS total_revenue
FROM Customer_Segments
GROUP BY segment
ORDER BY total_revenue DESC;

-- Task 20: Category Benchmark Analysis (AVG() OVER + LAG())
WITH Top_5_Categories AS (
    SELECT TOP 5
        COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS category,
        SUM(oi.price) AS total_rev
    FROM olist_orders o
    INNER JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    LEFT JOIN olist_products p
        ON p.product_id = oi.product_id
    WHERE o.order_status = 'delivered'
      AND COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') <> 'Unknown'
    GROUP BY COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown')
    ORDER BY total_rev DESC
),
Yearly_Category_Sales AS (
    SELECT
        COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') AS category,
        YEAR(CAST(o.order_purchase_timestamp AS DATE)) AS order_year,
        SUM(oi.price) AS yearly_rev
    FROM olist_orders o
    INNER JOIN olist_order_items oi
        ON o.order_id = oi.order_id
    LEFT JOIN olist_products p
        ON p.product_id = oi.product_id
    WHERE o.order_status = 'delivered'
      AND YEAR(CAST(o.order_purchase_timestamp AS DATE)) IN (2016, 2017, 2018)
      AND COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown') IN (
          SELECT category FROM Top_5_Categories
      )
    GROUP BY
        COALESCE(NULLIF(TRIM(p.product_category_name), ''), 'Unknown'),
        YEAR(CAST(o.order_purchase_timestamp AS DATE))
)
SELECT
    category,
    order_year,
    yearly_rev,
    ROUND(AVG(yearly_rev) OVER (PARTITION BY category), 2) AS multi_year_avg,
    ROUND(yearly_rev - AVG(yearly_rev) OVER (PARTITION BY category), 2) AS diff_from_avg,
    yearly_rev - LAG(yearly_rev) OVER (PARTITION BY category ORDER BY order_year) AS yoy_dollar_change
FROM Yearly_Category_Sales
ORDER BY category, order_year;