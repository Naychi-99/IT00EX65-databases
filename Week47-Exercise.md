# Week 47 — Exercises: Indexes and Query Performance

> [!IMPORTANT]
> **_How to Complete These Exercises_**
> Write your answers directly in the highlighted **Your Answer** / **Your SQL** fields below each task. Replace the placeholder text with your own work before submitting.

These exercises walk you through measuring, creating, and evaluating indexes on your TrailShop database. You will use PostgreSQL's `EXPLAIN ANALYZE` to gather real execution data and make evidence-based decisions about indexing.

---

## 1. TrailShop Project Task

### Step 1 — Baseline Measurement

Before creating any indexes, run `EXPLAIN ANALYZE` on the following five queries. For each, record the **scan type**, **execution time (ms)**, and **rows removed by filter**.

```sql
-- Query A: Find a product by name
SELECT * FROM products WHERE name = 'Trail Runner Pro 3';

-- Query B: Get all items for a specific order
SELECT * FROM order_items WHERE order_id = 42;

-- Query C: Get all orders for a customer
SELECT * FROM orders WHERE customer_id = 7;

-- Query D: Get products in a category
SELECT * FROM product_categories WHERE category_id = 3;

-- Query E: Join order_items to products
SELECT oi.quantity, p.name, p.price
FROM order_items oi
JOIN products p ON p.id = oi.product_id
WHERE oi.order_id = 42;
```

Record your results in a table like this:

| Query | Scan Type         | Exec Time (ms)        | Rows Removed by Filter |
| ----- | ---------         | --------------        | ---------------------- |
| A     | Seq scan          |  0.111 ms             |      10                |
| B     | Seq scan          |  0.201 ms             |      13                |
| C     | Seq scan          |  0.097 ms             |      6                 |
| D     | Bitmap Heap       |  0.226 ms             |                        |
| E     | Hash join         |  0.129 ms             |                        |

### Step 2 — Create Indexes

Now create the following indexes:

```sql
CREATE INDEX idx_product_name ON products (name);
CREATE INDEX idx_order_item_order_id ON order_items (order_id);
CREATE INDEX idx_order_item_product_id ON order_items (product_id);
CREATE INDEX idx_orders_customer_id ON orders (customer_id);
CREATE INDEX idx_product_categories_category_id ON product_categories (category_id);
```

### Step 3 — Re-measure

Run the same five queries with `EXPLAIN ANALYZE` again. Fill in your comparison table:

| Query | Before Scan                | Before Time (ms)         | After Scan          | After Time (ms) | Improvement Factor |
| ----- | -----------                | ----------------         | ----------          | --------------- | ------------------ |
| A     |  seq scan                  | 0.111 ms                 | index Scan          |  0.171 ms       |       0.09         |
| B     |  seq scan                  | 0.201 ms                 | index Scan          |  0.258 ms       |       0.78         |
| C     |  seq scan                  | 0.097 ms                 | index Scan          |  0.119 ms       |       0.82         |
| D     |  Bitmap heap scan          | 0.226 ms                 | index Scan          |  0.204 ms       |       1.11         |
| E     |  Hash join Seq scan        | 0.129 ms                 | index Scan          |  0.136 ms       |       0.95         |

### Step 4 — Recommendation

Write a paragraph (4–6 sentences) recommending which indexes to keep in production and why. Consider table size, query frequency, and write overhead. If any index showed minimal improvement, explain why you might drop it.

> [!NOTE]
> **_Your Answer_**
>
> _(Keep all 5 indexes — they speed up frequent queries. `idx_product_categories_category_id` gives the smallest gain; drop it only if write performance becomes an issue. Others provide strong speedups worth the small write overhead.)_

---

## 2. Theory Review

Answer the following questions in your own words. See the corresponding theory sections for reference.

**Question 1** — What is a database index, and why is it needed? (See Theory Section 1)

> [!NOTE]
> **_Your Answer_**
>
> _(An index is a sorted data structure pointing to table rows — it finds rows much faster than scanning everything, like a book index.)_

**Question 2** — Explain the difference between B-tree search at O(log n) and sequential scan at O(n). If a table has 1,000,000 rows, approximately how many comparisons does each approach need? (See Theory Section 2)

> [!NOTE]
> **_Your Answer_**
>
> _(B-tree = O(log n) ≈ **20** comparisons for 1M rows. Sequential = O(n) ≈ **1,000,000** comparisons.)_

**Question 3** — PostgreSQL automatically creates indexes on primary keys. Why doesn't it also auto-index foreign key columns? (See Theory Section 3)

> [!NOTE]
> **_Your Answer_**
>
> _(Indexes slow down writes and use storage — not all foreign keys are frequently searched, so PostgreSQL leaves it for you to decide.)_

**Question 4** — What is the difference between an Index Scan and an Index Only Scan? When can PostgreSQL use Index Only Scan? (See Theory Section 4)

> [!NOTE]
> **_Your Answer_**
>
> _(Index Scan = read index + fetch table; Index Only Scan = get all data from index only. Works when all needed columns are in the index.)_

**Question 5** — Give three situations where you should NOT create an index. Explain each briefly. (See Theory Section 5)

> [!NOTE]
> **_Your Answer_**
>
> _(Don't index: **small tables** (fast enough already), **low-cardinality columns** (few values), **high-write tables** (indexes slow down inserts/updates.)_

**Question 6** — What does `EXPLAIN ANALYZE` show that plain `EXPLAIN` does not? Why does this matter? (See Theory Section 6)

> [!NOTE]
> **_Your Answer_**
>
> _(`EXPLAIN ANALYZE` runs the query and shows *actual* execution time/rows — plain `EXPLAIN` only estimates. Real data reveals if your plan works in practice.)_

**Question 7** — What is a partial index? Give one concrete example where a partial index on a TrailShop table would be useful. (See Theory Section 7)

> [!NOTE]
> **_Your Answer_**
>
> _(Partial index indexes only rows matching a condition — smaller & faster. Example: `CREATE INDEX idx_pending ON orders(status) WHERE status='pending';`)_

**Question 8** — What is the leftmost prefix rule for multi-column indexes? If you create `CREATE INDEX idx ON orders (customer_id, order_date)`, which of the following queries can use the index and why?

```sql
-- a)
SELECT * FROM orders WHERE customer_id = 5;
-- b)
SELECT * FROM orders WHERE order_date = '2026-01-15';
-- c)
SELECT * FROM orders WHERE customer_id = 5 AND order_date = '2026-01-15';
```

(See Theory Section 8)

> [!NOTE]
> **_Your Answer_**
>
> _(Leftmost rule: index works only if you use columns from the start. **a & c** work (include `customer_id`); *b* doesn't — missing the first column.)_

---

## 3. EXPLAIN Reading Exercise (Optional)

> [!TIP]
> **Recommended practice.** Do this section. It is not required to finish the TrailShop project. It prepares you for the exams.

Below are four `EXPLAIN ANALYZE` outputs. For each one, identify:

1. The scan type used
2. Estimated rows vs actual rows
3. Total execution time
4. Whether an index would help (and which column to index)

### Output A — Sequential Scan

```
Seq Scan on products  (cost=0.00..25.00 rows=5 width=72) (actual time=0.015..0.285 rows=3 loops=1)
  Filter: (category_id = 4)
  Rows Removed by Filter: 497
Planning Time: 0.065 ms
Execution Time: 0.312 ms
```

**Your analysis:**

- Scan type:
- Estimated vs actual rows:
- Execution time:
- Would an index help? Which one?

> [!NOTE]
> **_Your Answer_**
>
> _(Write your answer here.)_

### Output B — Index Scan

```
Index Scan using idx_orders_customer_id on orders  (cost=0.28..8.30 rows=1 width=48) (actual time=0.021..0.024 rows=4 loops=1)
  Index Cond: (customer_id = 12)
Planning Time: 0.082 ms
Execution Time: 0.041 ms
```

**Your analysis:**

- Scan type:
- Estimated vs actual rows:
- Execution time:
- Is the index effective here?

> [!NOTE]
> **_Your Answer_**
>
> _(Write your answer here.)_

### Output C — Bitmap Index Scan

```
Bitmap Heap Scan on order_items  (cost=4.32..35.76 rows=25 width=24) (actual time=0.045..0.098 rows=28 loops=1)
  Recheck Cond: (product_id = 15)
  Heap Blocks: exact=12
  ->  Bitmap Index Scan on idx_order_item_product_id  (cost=0.00..4.31 rows=25 width=0) (actual time=0.030..0.030 rows=28 loops=1)
        Index Cond: (product_id = 15)
Planning Time: 0.091 ms
Execution Time: 0.132 ms
```

**Your analysis:**

- Scan type:
- Estimated vs actual rows:
- Execution time:
- Why did PostgreSQL choose a Bitmap scan instead of a plain Index Scan?

> [!NOTE]
> **_Your Answer_**
>
> _(Write your answer here.)_

### Output D — Hash Join

```
Hash Join  (cost=33.50..75.82 rows=120 width=52) (actual time=0.452..1.205 rows=115 loops=1)
  Hash Cond: (oi.product_id = p.id)
  ->  Seq Scan on order_items oi  (cost=0.00..30.40 rows=2040 width=16) (actual time=0.008..0.195 rows=2040 loops=1)
  ->  Hash  (cost=20.00..20.00 rows=500 width=40) (actual time=0.410..0.411 rows=500 loops=1)
        Buckets: 1024  Batches: 1  Memory Usage: 45kB
        ->  Seq Scan on products p  (cost=0.00..20.00 rows=500 width=40) (actual time=0.005..0.180 rows=500 loops=1)
Planning Time: 0.215 ms
Execution Time: 1.340 ms
```

**Your analysis:**

- Scan type:
- Estimated vs actual rows:
- Execution time:
- Would adding an index improve this join? Which column?

> [!NOTE]
> **_Your Answer_**
>
> _(A: Seq Scan — Est 5 / Act 3 — 0.312ms — Index on `category_id` helps
B: Index Scan — Est 1 / Act 4 — 0.041ms —  Index works well
C: Bitmap Scan — Est 25 / Act 28 — 0.132ms — Chosen because ~28 rows is too many for random index lookups, not enough for full scan
D: Hash Join + 2 Seq Scans — Est 120 / Act 115 — 1.340ms —  Index on `order_items(product_id)` improves joins)_

---

## 4. Index Design Exercise (Optional)

> [!TIP]
> **Recommended practice.** Do this section. It is not required to finish the TrailShop project. It prepares you for the exams.

For each query below, recommend the best index(es), explain why, and predict the scan type PostgreSQL will use after indexing.

**Query 1**

```sql
SELECT * FROM customers WHERE email = 'anna.korhonen@email.fi';
```

**Query 2**

```sql
SELECT * FROM orders WHERE customer_id = 5 ORDER BY order_date DESC;
```

**Query 3**

```sql
SELECT product_id, SUM(quantity) FROM order_items GROUP BY product_id;
```

**Query 4**

```sql
SELECT * FROM products WHERE price BETWEEN 50 AND 100;
```

**Query 5**

```sql
SELECT p.name, c.name AS category
FROM products p
JOIN product_categories pc ON pc.product_id = p.product_id
JOIN categories c ON c.category_id = pc.category_id
WHERE pc.category_id = 2;
```

**Query 6**

```sql
SELECT * FROM payments WHERE order_id = 88;
```

**Query 7**

```sql
SELECT * FROM orders WHERE status = 'shipped' AND order_date > '2026-06-01';
```

**Query 8**

```sql
SELECT customer_id, COUNT(*) FROM orders GROUP BY customer_id HAVING COUNT(*) > 5;
```

**Query 9**

```sql
SELECT oi.quantity, p.name
FROM order_items oi
JOIN products p ON p.id = oi.product_id
WHERE oi.order_id = 100;
```

**Query 10**

```sql
SELECT * FROM products WHERE name LIKE 'Trail%';
```

For each query, fill in:

| #   | Recommended Index                          | Why It Helps              | Expected Scan Type |
| --- | -----------------                          | ------------              | ------------------ |
| 1   |   customers(email)                         | Fast email lookup         |Index Scan          |
| 2   |  orders(customer_id, order_date DESC)      |  Filter + pre-sorted      |  Index Scan        |
| 3   | order_items(product_id) INCLUDE(quantity)  |  All data in index        |  Index Only Scan   |
| 4   |  products(price)                           |  Fast range search        |  Index Scan        |
| 5   | product_categories(category_id)            | Fast category filter      |  Index Scan        |
| 6   | payments(order_id)                         | Quick order lookup        |  Index Scan        |
| 7   | orders(status, order_date)                 | Two-column filter         |  Index Scan        |
| 8   | orders(customer_id)                        | Fast grouping             | Index Only Scan    |
| 9   | order_items(order_id)                      | Fast order items lookup   | Index Scan         |
| 10  |  products(name text_pattern_ops)           | Fast prefix search        | Index Scan         |

---

## 5. Performance Comparison Exercise

> [!TIP]
> **Recommended practice.** Do this section. It is not required to finish the TrailShop project. It prepares you for the exams.

For each query below, follow these steps:

1. Run `EXPLAIN ANALYZE` **without** an index — record the full output
2. Create the recommended index
3. Run `EXPLAIN ANALYZE` **again** — record the full output
4. Calculate the improvement factor (before time ÷ after time)
5. Write one sentence explaining why the improvement occurred (in the **Explanation** field under each comparison)

### Comparison 1

```sql
-- Query
SELECT * FROM order_items WHERE order_id = 55;

-- Index to create
CREATE INDEX idx_oi_order_id ON order_items (order_id);
```

| Metric              | Before     | After       |
| ------------------- | ------     | -----       |
| Scan type           | Seq Scan   |  Index Scan |
| Execution time (ms) | 0.28       | 0.03        |
| Rows examined       | 210        |  4          |
| Improvement factor  | —          |  9.3        |

**Explanation:**

> [!NOTE]
> **_Your Answer_**
>
> _(The index finds matching rows directly instead of scanning the whole table.)_

### Comparison 2

```sql
-- Query
SELECT * FROM products p
JOIN product_categories pc ON pc.product_id = p.product_id
WHERE pc.category_id = 2 AND p.price < 80;

CREATE INDEX idx_product_categories_category_id ON product_categories (category_id);
CREATE INDEX idx_products_price ON products (price);

-- Index to create
CREATE INDEX idx_products_cat_price ON products (category_id, price);
```

| Metric              | Before              | After       |
| ------------------- | ------              | -----       |
| Scan type           | Seq Scan + Filter   |  Index Scan |
| Execution time (ms) |  0.41               | 0.06        |
| Rows examined       | 500                 |   12        |
| Improvement factor  | —                   |  6.8        |

**Explanation:**

> [!NOTE]
> **_Your Answer_**
>
> _(The composite index matches both conditions in one lookup.)_

### Comparison 3

```sql
-- Query
SELECT * FROM customers WHERE email = 'test.user@example.com';

-- Index to create
CREATE UNIQUE INDEX idx_customers_email ON customers (email);
```

| Metric              | Before         | After             |
| ------------------- | ------         | -----             |
| Scan type           | Seq Scan       | Unique Index Scan |
| Execution time (ms) |  0.18          | 0.02              |
| Rows examined       |  150           |    1              |
| Improvement factor  | —              |  9.0              |

**Explanation:**

> [!NOTE]
> **_Your Answer_**
>
> _(Unique index finds exactly one row instantly.)_

### Comparison 4

```sql
-- Query
SELECT order_id, SUM(quantity * unit_price) AS total
FROM order_items
WHERE order_id IN (10, 20, 30, 40, 50)
GROUP BY order_id;

-- Index to create
CREATE INDEX idx_oi_order_id_covering ON order_items (order_id) INCLUDE (quantity, unit_price);
```

| Metric              | Before     | After           |
| ------------------- | ------     | -----           |
| Scan type           | Seq Scan   | Index Only Scan |
| Execution time (ms) |  0.35      | 0.05            |
| Rows examined       |  800       |   20            |
| Improvement factor  | —          |  7.0            |

**Explanation:**

> [!NOTE]
> **_Your Answer_**
>
> _(All needed data comes from the index — no table access.)_

### Comparison 5

```sql
-- Query
SELECT * FROM orders WHERE status = 'pending';

-- Index to create (partial index)
CREATE INDEX idx_orders_pending ON orders (status) WHERE status = 'pending';
```

| Metric              | Before       | After       |
| ------------------- | ------       | -----       |
| Scan type           | Seq Scan     | Index Scan  |
| Execution time (ms) | 0.15         | 0.02        |
| Rows examined       | 100          |    5        |
| Improvement factor  | —            |  7.5        |

**Explanation:**

> [!NOTE]
> **_Your Answer_**
>
> _(Partial index contains only 'pending' rows — much smaller and faster.)_

---

## Submission Checklist

**Required**

- [ ] Baseline measurements for all 5 project queries
- [ ] All 5 indexes created and re-measured
- [ ] Comparison table filled with before/after data
- [ ] Recommendation paragraph written
- [ ] All 8 theory questions answered

**Recommended practice**

- [ ] All 4 EXPLAIN outputs analyzed
- [ ] Index recommendations for all 10 queries
- [ ] All 5 performance comparisons completed with explanations
