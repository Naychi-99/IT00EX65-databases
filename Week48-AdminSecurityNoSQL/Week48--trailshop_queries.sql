-- =====================================================================
-- TrailShop - Query collection (Week 48)
-- Run after trailshop_final.sql.
-- =====================================================================

-- Q1 (3+ table JOIN): What did each customer buy, and when?
-- Joins customers, orders, order_items and products.
SELECT c.first_name || ' ' || c.last_name AS customer,
       o.order_id,
       o.order_date::date                  AS order_date,
       p.name                              AS product,
       oi.quantity,
       oi.quantity * oi.unit_price         AS line_total
FROM customers c
JOIN orders      o  ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
JOIN products    p  ON p.product_id  = oi.product_id
WHERE o.status <> 'cancelled'
ORDER BY o.order_date, o.order_id, p.name;

-- Q2 (GROUP BY + HAVING): Which categories earned more than 150 EUR in
-- non-cancelled orders, and how many units did they sell?
SELECT cat.name                                  AS category,
       SUM(oi.quantity)                          AS units_sold,
       SUM(oi.quantity * oi.unit_price)          AS revenue
FROM categories cat
JOIN product_categories pc ON pc.category_id = cat.category_id
JOIN order_items oi        ON oi.product_id  = pc.product_id
JOIN orders o              ON o.order_id     = oi.order_id
WHERE o.status <> 'cancelled'
GROUP BY cat.category_id, cat.name
HAVING SUM(oi.quantity * oi.unit_price) > 150
ORDER BY revenue DESC;

-- Q3 (correlated subquery): Which products cost more than the average price
-- of the products in the same category?
SELECT DISTINCT p.name, p.price, c.name AS category
FROM products p
JOIN product_categories pc ON pc.product_id  = p.product_id
JOIN categories c          ON c.category_id  = pc.category_id
WHERE p.price > (
        SELECT AVG(p2.price)
        FROM products p2
        JOIN product_categories pc2 ON pc2.product_id = p2.product_id
        WHERE pc2.category_id = pc.category_id      -- refers to the outer row
      )
ORDER BY c.name, p.price DESC;

-- Q4 (CTE + CASE): How should customers be segmented by lifetime spend?
-- Uses the v_order_totals logic in a CTE and labels each customer.
WITH customer_spend AS (
    SELECT c.customer_id,
           c.first_name || ' ' || c.last_name AS customer,
           COALESCE(SUM(oi.quantity * oi.unit_price), 0) AS total_spent
    FROM customers c
    LEFT JOIN orders o       ON o.customer_id = c.customer_id AND o.status <> 'cancelled'
    LEFT JOIN order_items oi ON oi.order_id   = o.order_id
    GROUP BY c.customer_id, c.first_name, c.last_name
)
SELECT customer,
       total_spent,
       CASE
           WHEN total_spent >= 300 THEN 'Gold'
           WHEN total_spent >= 150 THEN 'Silver'
           WHEN total_spent >   0  THEN 'Bronze'
           ELSE 'No purchases'
       END AS segment
FROM customer_spend
ORDER BY total_spent DESC;

-- Q5 (CASE): Which products need restocking, and how urgent is it?
SELECT name,
       stock_quantity,
       CASE
           WHEN stock_quantity = 0  THEN 'Out of stock'
           WHEN stock_quantity < 10 THEN 'Reorder now'
           WHEN stock_quantity < 30 THEN 'Watch'
           ELSE 'OK'
       END AS stock_status
FROM products
ORDER BY stock_quantity;

-- Q6 (set operation: INTERSECT): Which customers have both bought products
-- and written a review? (uses the new reviews table)
SELECT customer_id FROM orders  WHERE status <> 'cancelled'
INTERSECT
SELECT customer_id FROM reviews;

-- Q7 (set operation: EXCEPT): Which products have never been ordered?
SELECT product_id, name FROM products
EXCEPT
SELECT p.product_id, p.name
FROM products p
JOIN order_items oi ON oi.product_id = p.product_id;

-- Q8 (set operation: UNION): Who are all the customers who interacted with
-- TrailShop through orders or reviews, and in which way?
SELECT customer_id, 'ordered'  AS activity FROM orders
UNION
SELECT customer_id, 'reviewed' AS activity FROM reviews
ORDER BY customer_id, activity;

-- Q9 (new table: reviews): Which products have the best average rating, and
-- how many reviews support it? (products with at least 1 review)
SELECT p.name,
       COUNT(r.review_id)      AS review_count,
       ROUND(AVG(r.rating), 2) AS avg_rating
FROM products p
JOIN reviews r ON r.product_id = p.product_id
GROUP BY p.product_id, p.name
ORDER BY avg_rating DESC, review_count DESC;

-- Q10 (new tables: reviews + review_votes): Which reviews did other
-- customers find most helpful?
SELECT p.name AS product,
       r.title,
       r.rating,
       COUNT(*) FILTER (WHERE v.is_helpful)     AS helpful_votes,
       COUNT(*) FILTER (WHERE NOT v.is_helpful) AS unhelpful_votes
FROM reviews r
JOIN products p      ON p.product_id = r.product_id
JOIN review_votes v  ON v.review_id  = r.review_id
GROUP BY r.review_id, p.name, r.title, r.rating
ORDER BY helpful_votes DESC, r.review_id;

-- Q11 (correlated EXISTS, new table): Which reviews are "verified purchase"
-- reviews, i.e. written by a customer who actually bought that product?
SELECT r.review_id,
       p.name AS product,
       r.rating,
       EXISTS (
           SELECT 1
           FROM orders o
           JOIN order_items oi ON oi.order_id = o.order_id
           WHERE o.customer_id = r.customer_id
             AND oi.product_id = r.product_id
             AND o.status <> 'cancelled'
       ) AS verified_purchase
FROM reviews r
JOIN products p ON p.product_id = r.product_id
ORDER BY r.review_id;

-- Q12 (LEFT JOIN anti-pattern): Which orders have no completed payment yet?
SELECT o.order_id, o.status, t.order_total
FROM orders o
JOIN v_order_totals t ON t.order_id = o.order_id
LEFT JOIN payments p  ON p.order_id = o.order_id AND p.status = 'completed'
WHERE p.payment_id IS NULL;

-- Q13 (aggregation by month): What was the monthly revenue from completed payments?
SELECT date_trunc('month', paid_at)::date AS month,
       COUNT(*)                           AS payments,
       SUM(amount)                        AS revenue
FROM payments
WHERE status = 'completed'
GROUP BY date_trunc('month', paid_at)
ORDER BY month;
