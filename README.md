# Olist E-Commerce Sales & Operations Analysis (SQL Server)

An end to end exploratory data analysis and business performance reporting project built using **SQL Server (T-SQL)** on the Brazilian Olist E-Commerce public dataset.

This repository contains 20 structured SQL queries organized across three progressive levels of complexity: data quality and operations, executive KPIs and geographic performance, and advanced time series, segmentation, and benchmarking analytics.

---

## Project Overview

The goal of this project is to transform raw transactional e-commerce tables into clear, actionable business insights covering revenue trends, delivery reliability, customer retention, and product category performance.

All queries are written in `01_olist_eda.sql` using SQL Server syntax, with strict attention to data cleaning, join granularity, and readable CTE structures.

## Dataset & Schema

The analysis uses four core tables from the **Olist E-Commerce dataset**:
* `olist_orders`: Order timestamps, delivery dates, and fulfillment status.
* `olist_order_items`: Line item prices, freight values, and product IDs per order.
* `olist_customers`: Customer locations (`customer_city`, `customer_state`) and `customer_unique_id` for tracking repeat buyers.
* `olist_products`: Product category names and physical attributes (weight in grams).

## Analytical Structure (20 Tasks)

### 1. Data Quality & Operational Health (Tasks 0 to 6)
* Audited order statuses, missing category names, and missing delivery dates.
* Calculated the total business date span and delivery speed (`MIN`, `MAX`, `AVG` days) for delivered orders.
* Evaluated **On Time vs. Late deliveries** by comparing estimated and actual delivery dates.
* Measured the overall **freight to price ratio** and identified high value orders (3+ items and total price > 500).
* Segmented products into weight tiers (`Light`, `Medium`, `Heavy`, `Unknown`).

### 2. Executive KPIs & Geographic Performance (Tasks 7 to 12)
* Built a unified executive KPI summary table using `UNION ALL` (revenue, customers, orders, items sold, freight cost, and average item price).
* Analyzed revenue, orders, and unique customers across states and identified the **Top 10 cities by Average Order Value (AOV)** (filtered to cities with 100+ unique orders).
* Cleaned null and blank product categories into `'Unknown'` to report accurate category revenue.
* Calculated the **repeat buyer rate** (`customer_unique_id` placing 1 vs. 2+ orders).
* Used a subquery to isolate products priced strictly above the catalog average.

### 3. Time Series & Growth Analytics (Tasks 13 to 15)
* Tracked monthly delivered orders, unique customers, and revenue using `DATETRUNC`.
* Built **cumulative running totals** and **3 month moving averages** to smooth monthly fluctuations.
* Calculated **Month over Month (MoM) revenue growth** using `LAG()`, with divide by zero protection (`NULLIF`) and clean percentage formatting.

### 4. Advanced Segmentation & Benchmarking (Tasks 16 to 20)
* Measured each category's **part to whole share** of grand total revenue.
* Extracted the **Top 3 products per category** using `DENSE_RANK()` partitioned by category.
* Identified the **Top 5 and Bottom 5 revenue categories** (excluding `'Unknown'`) using `RANK()`.
* Segmented customers into **VIP**, **Regular**, and **One Time / Low Spend** tiers based on total spend and distinct order count.
* Benchmarked the **Top 5 categories** across 2016 to 2018 against their multi year average (`AVG() OVER`) and calculated YoY dollar change (`LAG()`).

## Key Technical Practices Applied
* **Join Granularity Protection:** Used `COUNT(DISTINCT o.order_id)` and `COUNT(DISTINCT c.customer_unique_id)` across one to many joins to prevent double counting orders or inflating repeat buyer segments.
* **Data Cleaning:** Consistently handled nulls and whitespace strings with `COALESCE(NULLIF(TRIM(...), ''), 'Unknown')`.
* **Safe Math & Formatting:** Used `NULLIF(..., 0)` to guard against division by zero and multiplied by `100.0` to avoid integer truncation.
* **Readable Query Architecture:** Separated aggregations, window functions, and presentation formatting using multi step Common Table Expressions (CTEs).

## Key Analytical Notes
* Early launch months in late 2016 show unusually high MoM percentage jumps due to a very small starting revenue base before volume scaled in 2017.
* Filtering specifically for `order_status = 'delivered'` keeps revenue, growth, and segmentation metrics aligned strictly with fulfilled transactions.

## Tools & Skills
* **Database:** Microsoft SQL Server (SSMS)
* **SQL Techniques:** `JOIN`s, `UNION ALL`, Subqueries, CTEs, `CASE WHEN`, `COALESCE`/`NULLIF`, `DATETRUNC`, `DATEDIFF`, and Window Functions (`SUM OVER`, `AVG OVER`, `LAG`, `RANK`, `DENSE_RANK`).

## How to Run
1. Load the Olist E-Commerce CSV files into a SQL Server database named `OlistEcommerce`.
2. Open `01_olist_eda.sql` in SQL Server Management Studio (SSMS).
3. Run the script top to bottom or highlight individual task blocks to inspect outputs.
