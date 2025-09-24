# Northwind SQL Case Study (Pro)

**Summary:** End-to-end SQL analysis of the classic Northwind trading dataset using SQLite.  
Covers revenue growth (YoY), customer value, product mix, supplier and shipper performance, simple cohorts, and basket analysis.

---

## 🔧 How to Reproduce

1. Download the database file: `northwind.db` (SQLite build of Northwind).  
2. Open **https://sqliteonline.com** → keep engine as **SQLite**.  
3. Click the **📂 folder** (Open DB) → select `northwind.db`.  
4. Open [`/sql/northwind_case_study_pro.sql`](sql/northwind_case_study_pro.sql).  
5. Run each section (between the comment bars).  
6. After each query:
   - **Screenshot** the results (see `/screenshots` filenames)  
   - **Right-click in the result grid → Export → CSV** (save into `/results` with the given names)

---

## 📊 Key Results (fill these after running)

- **Total revenue:** `<fill>` across **`<fill>`** orders (Section 1.1)  
- **Revenue by year (YoY):** peak in `<fill year>` with **`<fill>%` YoY** (1.2)  
- **Top customer:** `<fill company>` with revenue **`<fill>`** and **`<fill>`** orders (2.1)  
- **Top country by ARPU:** `<fill>` (2.2)  
- **Top category by revenue:** `<fill>` (3.1); **Top product:** `<fill>` (3.2)  
- **Best shipper (fastest):** `<fill>` avg **`<fill>`** days (4.1)  
- **Lowest late rate:** `<fill shipper>` at **`<fill>%`** (4.2)  
- **Repeaters present:** `<fill>` customers with >1 order; cohort examples in screenshot (6)  
- **Common product pairs:** e.g., `<Product A + Product B>` `(<N> co-purchases)` (7)

---

## 🗂 Repository Layout

/sql → SQL script(s)
/results → CSV exports of query outputs
/screenshots → Cropped result screenshots
README.md → This file


---

## 🧠 Analysis Outline (what the script includes)

- **Revenue & Growth:** yearly and monthly trends, YoY deltas.  
- **Customer Value:** LTV (top customers), ARPU by country, AOV & basket depth.  
- **Product Mix:** categories/products by revenue; supplier contribution.  
- **Shipping Performance:** days to ship; late shipment rate by shipper.  
- **Cohorts/Repeaters:** first-order month; repeater flag.  
- **Basket Pairs:** frequently co-purchased product pairs.  
- **Data Quality checks** for nulls/anomalies.

---

## 💻 Tech

- SQLite (browser-based via sqliteonline.com)  
- Dataset: Northwind (SQLite build)

---

## 📎 Artifacts

- Full script: [`/sql/northwind_case_study_pro.sql`](sql/northwind_case_study_pro.sql)  
- CSV results: see `/results`  
- Screenshots: see `/screenshots`

---

## ✍️ Author

- `Dylan Grant` — Data Analyst Portfolio
