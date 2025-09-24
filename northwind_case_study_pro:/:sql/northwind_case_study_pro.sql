/* ==========================================================
   SQL Case Study (Pro): Northwind Trading Co.
   Author: Dylan Grant
   DB: Northwind (SQLite)
   Goal: Analyze revenue, growth, margins, customers, products,
         suppliers, shipping performance, cohorts & baskets.
   ========================================================== */

-- Quick schema peek (optional)
SELECT name FROM sqlite_master WHERE type='table' ORDER BY name;

/* ==========================================================
   1) Revenue Snapshot, AOV, Units
   ---------------------------------------------------------- */

-- 1.1 Overall revenue (invoices) and order count
-- Revenue is computed from Order Details lines (UnitPrice * Quantity * (1-Discount))
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value,
    SUM("Order Details".Quantity) AS units
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
)
SELECT
  ROUND(SUM(order_value), 2) AS total_revenue,
  COUNT(*)                   AS order_count,
  ROUND(AVG(order_value), 2) AS avg_order_value,
  ROUND(SUM(units), 0)       AS total_units
FROM order_line_value;

-- 1.2 Revenue by year + YoY growth (using Orders.OrderDate)
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
),
rev_by_order AS (
  SELECT
    o.OrderID,
    strftime('%Y', o.OrderDate) AS year,
    olv.order_value
  FROM Orders o
  JOIN order_line_value olv ON olv.OrderID = o.OrderID
)
SELECT
  year,
  ROUND(SUM(order_value), 2)                                 AS revenue,
  COUNT(*)                                                   AS orders,
  ROUND(SUM(order_value)
        - LAG(SUM(order_value)) OVER (ORDER BY year), 2)     AS revenue_abs_change,
  ROUND(100.0 * (SUM(order_value)
        - LAG(SUM(order_value)) OVER (ORDER BY year))
        / NULLIF(LAG(SUM(order_value)) OVER (ORDER BY year), 0), 2) AS revenue_yoy_pct
FROM rev_by_order
GROUP BY year
ORDER BY year;

-- 1.3 Monthly revenue trend (YYYY-MM)
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
)
SELECT
  strftime('%Y-%m', o.OrderDate) AS year_month,
  ROUND(SUM(olv.order_value), 2) AS revenue,
  COUNT(*)                       AS orders
FROM Orders o
JOIN order_line_value olv ON olv.OrderID = o.OrderID
GROUP BY strftime('%Y-%m', o.OrderDate)
ORDER BY year_month;

/* ==========================================================
   2) Customer Value: LTV, ARPU, AOV, Country Mix
   ---------------------------------------------------------- */

-- 2.1 Top 15 customers by lifetime revenue
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
),
cust_spend AS (
  SELECT
    o.CustomerID,
    ROUND(SUM(olv.order_value), 2) AS lifetime_revenue,
    COUNT(*)                       AS orders
  FROM Orders o
  JOIN order_line_value olv ON olv.OrderID = o.OrderID
  GROUP BY o.CustomerID
)
SELECT
  c.CustomerID,
  c.CompanyName AS customer_name,
  c.Country,
  cs.lifetime_revenue,
  cs.orders
FROM Customers c
JOIN cust_spend cs ON cs.CustomerID = c.CustomerID
ORDER BY cs.lifetime_revenue DESC
LIMIT 15;

-- 2.2 ARPU by country (avg revenue per unique customer)
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
),
cust_spend AS (
  SELECT
    o.CustomerID,
    SUM(olv.order_value) AS revenue
  FROM Orders o
  JOIN order_line_value olv ON olv.OrderID = o.OrderID
  GROUP BY o.CustomerID
)
SELECT
  c.Country,
  ROUND(AVG(cs.revenue), 2) AS arpu,
  COUNT(*)                  AS unique_customers
FROM Customers c
JOIN cust_spend cs ON cs.CustomerID = c.CustomerID
GROUP BY c.Country
ORDER BY arpu DESC, unique_customers DESC;

-- 2.3 AOV and items per order (confirmation)
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value,
    SUM("Order Details".Quantity) AS units
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
)
SELECT
  ROUND(AVG(order_value), 2) AS avg_order_value,
  ROUND(AVG(units), 2)       AS avg_items_per_order
FROM order_line_value;

-- 2.4 Customer tiers by revenue (Top/Mid/Long Tail)
WITH order_line_value AS (
  SELECT
    "Order Details".OrderID,
    SUM("Order Details".UnitPrice * "Order Details".Quantity * (1.0 - "Order Details".Discount)) AS order_value
  FROM "Order Details"
  GROUP BY "Order Details".OrderID
),
cust_rev AS (
  SELECT
    o.CustomerID,
    SUM(olv.order_value) AS revenue
  FROM Orders o
  JOIN order_line_value olv ON olv.OrderID = o.OrderID
  GROUP BY o.CustomerID
),
ranked AS (
  SELECT
    CustomerID,
    ROUND(revenue, 2) AS revenue,
    DENSE_RANK() OVER (ORDER BY revenue DESC) AS rnk,
    COUNT(*)  OVER ()                          AS total_cust
  FROM cust_rev
),
pct AS (
  SELECT
    CustomerID, revenue, rnk, total_cust,
    ROUND(100.0 * (rnk - 0.5) / total_cust, 1) AS approx_percentile
  FROM ranked
)
SELECT
  c.CustomerID,
  c.CompanyName AS customer_name,
  ROUND(p.revenue, 2) AS revenue,
  p.approx_percentile,
  CASE
    WHEN p.approx_percentile <= 10 THEN 'Top 10%'
    WHEN p.approx_percentile <= 40 THEN 'Mid 40%'
    ELSE 'Long Tail'
  END AS tier
FROM pct p
JOIN Customers c ON c.CustomerID = p.CustomerID
ORDER BY p.revenue DESC;

/* ==========================================================
   3) Product Mix & Margins (Line Gross, Est. Margin)
   ----------------------------------------------------------
   Note: Northwind has UnitPrice (sales) and a Product-level
   standard cost proxy is not always present in every variant.
   If your SQLite has a Cost column, use it; otherwise margin
   here is limited (use revenue focus).
   ---------------------------------------------------------- */

-- 3.1 Top categories by revenue & units
WITH line_value AS (
  SELECT
    od.OrderID,
    p.CategoryID,
    SUM(od.UnitPrice * od.Quantity * (1.0 - od.Discount)) AS revenue,
    SUM(od.Quantity)                                      AS units
  FROM "Order Details" od
  JOIN Products p ON p.ProductID = od.ProductID
  GROUP BY od.OrderID, p.CategoryID
)
SELECT
  ca.CategoryName,
  ROUND(SUM(lv.revenue), 2) AS revenue,
  SUM(lv.units)             AS units
FROM line_value lv
JOIN Categories ca ON ca.CategoryID = lv.CategoryID
GROUP BY ca.CategoryID
ORDER BY revenue DESC;

-- 3.2 Top 15 products by revenue
WITH product_rev AS (
  SELECT
    p.ProductID,
    p.ProductName,
    ROUND(SUM(od.UnitPrice * od.Quantity * (1.0 - od.Discount)), 2) AS revenue,
    SUM(od.Quantity)                                                 AS units
  FROM "Order Details" od
  JOIN Products p ON p.ProductID = od.ProductID
  GROUP BY p.ProductID, p.ProductName
)
SELECT * FROM product_rev
ORDER BY revenue DESC
LIMIT 15;

-- 3.3 Supplier contribution by revenue
WITH supplier_rev AS (
  SELECT
    s.SupplierID,
    s.CompanyName AS supplier_name,
    ROUND(SUM(od.UnitPrice * od.Quantity * (1.0 - od.Discount)), 2) AS revenue
  FROM "Order Details" od
  JOIN Products p ON p.ProductID = od.ProductID
  JOIN Suppliers s ON s.SupplierID = p.SupplierID
  GROUP BY s.SupplierID, s.CompanyName
)
SELECT * FROM supplier_rev
ORDER BY revenue DESC;

/* ==========================================================
   4) Shipping Performance & SLAs
   ----------------------------------------------------------
   Lead times and late shipments (ShippedDate > RequiredDate).
   ========================================================== */

-- 4.1 Average lead time (days) from order to ship, by shipper
SELECT
  sh.CompanyName AS shipper,
  ROUND(AVG(julianday(o.ShippedDate) - julianday(o.OrderDate)), 2) AS avg_days_to_ship,
  COUNT(*) AS order_count
FROM Orders o
JOIN Shippers sh ON sh.ShipperID = o.ShipVia
WHERE o.ShippedDate IS NOT NULL
GROUP BY sh.ShipperID
ORDER BY avg_days_to_ship;

-- 4.2 Late shipment rate by shipper (ShippedDate > RequiredDate)
SELECT
  sh.CompanyName AS shipper,
  ROUND(100.0 * SUM(CASE WHEN date(o.ShippedDate) > date(o.RequiredDate) THEN 1 ELSE 0 END)
        / COUNT(*), 2) AS late_pct,
  COUNT(*) AS orders
FROM Orders o
JOIN Shippers sh ON sh.ShipperID = o.ShipVia
WHERE o.ShippedDate IS NOT NULL AND o.RequiredDate IS NOT NULL
GROUP BY sh.ShipperID
ORDER BY late_pct DESC;

/* ==========================================================
   5) Sales Team Performance
   ----------------------------------------------------------
   Revenue managed by employee (the salesperson on the order).
   ========================================================== */

WITH order_value AS (
  SELECT
    od.OrderID,
    SUM(od.UnitPrice * od.Quantity * (1.0 - od.Discount)) AS order_value
  FROM "Order Details" od
  GROUP BY od.OrderID
)
SELECT
  e.EmployeeID,
  e.FirstName || ' ' || e.LastName AS rep_name,
  e.Title,
  ROUND(SUM(ov.order_value), 2)    AS revenue,
  COUNT(*)                         AS orders
FROM Orders o
JOIN order_value ov ON ov.OrderID = o.OrderID
JOIN Employees e ON e.EmployeeID = o.EmployeeID
GROUP BY e.EmployeeID, e.FirstName, e.LastName, e.Title
ORDER BY revenue DESC;

/* ==========================================================
   6) Cohorts & Repeat Purchase Signal
   ----------------------------------------------------------
   First order month per customer; total orders; repeater flag.
   ========================================================== */

WITH order_value AS (
  SELECT
    od.OrderID,
    SUM(od.UnitPrice * od.Quantity * (1.0 - od.Discount)) AS order_value
  FROM "Order Details" od
  GROUP BY od.OrderID
),
cust_orders AS (
  SELECT
    o.CustomerID,
    MIN(date(o.OrderDate))                        AS first_order_date,
    strftime('%Y-%m', MIN(o.OrderDate))          AS cohort_ym,
    COUNT(*)                                      AS total_orders,
    ROUND(SUM(ov.order_value), 2)                 AS lifetime_revenue
  FROM Orders o
  JOIN order_value ov ON ov.OrderID = o.OrderID
  GROUP BY o.CustomerID
)
SELECT
  c.CustomerID,
  c.CompanyName AS customer_name,
  co.cohort_ym,
  co.total_orders,
  co.lifetime_revenue,
  CASE WHEN co.total_orders > 1 THEN 1 ELSE 0 END AS is_repeater
FROM Customers c
JOIN cust_orders co ON co.CustomerID = c.CustomerID
ORDER BY co.lifetime_revenue DESC, co.total_orders DESC;

/* ==========================================================
   7) Simple Basket Analysis (Product Pair Frequency)
   ----------------------------------------------------------
   Which product pairs appear together on the same order?
   ========================================================== */

WITH pairs AS (
  SELECT
    a.ProductID AS product_a,
    b.ProductID AS product_b,
    a.OrderID
  FROM "Order Details" a
  JOIN "Order Details" b
    ON a.OrderID = b.OrderID
   AND a.ProductID < b.ProductID
)
SELECT
  pa.ProductName AS product_a_name,
  pb.ProductName AS product_b_name,
  COUNT(*)       AS co_purchase_count
FROM pairs p
JOIN Products pa ON pa.ProductID = p.product_a
JOIN Products pb ON pb.ProductID = p.product_b
GROUP BY p.product_a, p.product_b
HAVING co_purchase_count >= 2
ORDER BY co_purchase_count DESC, product_a_name, product_b_name
LIMIT 25;

/* ==========================================================
   8) Data Quality Quick Checks
   ---------------------------------------------------------- */

-- 8.1 Nulls in Orders key fields
SELECT
  SUM(CASE WHEN OrderID    IS NULL THEN 1 ELSE 0 END) AS null_orderid,
  SUM(CASE WHEN CustomerID IS NULL THEN 1 ELSE 0 END) AS null_customerid,
  SUM(CASE WHEN EmployeeID IS NULL THEN 1 ELSE 0 END) AS null_employeeid,
  SUM(CASE WHEN OrderDate  IS NULL THEN 1 ELSE 0 END) AS null_orderdate
FROM Orders;

-- 8.2 Negative or zero quantities / unit prices (should be none)
SELECT *
FROM "Order Details"
WHERE Quantity <= 0 OR UnitPrice <= 0
LIMIT 10;

/* ==========================================================
   END — Northwind Case Study (Pro)
   ========================================================== */
