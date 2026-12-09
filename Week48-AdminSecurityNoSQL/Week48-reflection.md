# Reflection — TrailShop Final Project

## What was the most challenging part of building this database?

The most challenging part was getting the referential integrity right — choosing the correct `ON DELETE` action for each foreign key and understanding when to use `CASCADE`, `RESTRICT`, or `SET NULL`. It took several attempts to ensure the database would prevent inconsistent data without making it impossible to clean up old records. Also, writing the schema script in the correct dependency order — creating parent tables before child tables — was trickier than expected; one wrong order and the whole script would fail. Balancing flexibility with data consistency was a constant challenge throughout.

## If you were to redesign it, what would you change and why?

I would add an `order_status_history` table instead of just a single `status` column in the orders table. This way, every status change — from `pending` → `paid` → `shipped` — would be recorded with a timestamp and who made the change. It would provide a complete audit trail rather than just showing the current state. I'd also separate the address information into its own table so customers can have both billing and shipping addresses stored separately. Finally, I would store historical prices in a separate table so that changing a product's price doesn't affect the records of what customers paid in the past.

## How does your final schema differ from your Week 38 version?

My Week 38 schema was very basic — just the seven core tables with simple data types and primary keys. It had almost no constraints beyond foreign keys and very little consideration for real-world usage. The final version adds comprehensive `CHECK` constraints to enforce business rules at the database level, indexes for query performance, roles for data security, views for simplified reporting, and a transaction block to ensure operations succeed or fail together. The biggest structural addition is the `product_reviews` table, which wasn't part of the original design at all. These changes were driven by learning that a database isn't just a place to store data — it must protect that data, keep it consistent, be fast to query, and be secure against misuse.

## What new table or tables did you add, and why did that feature need its own table?

I added the `product_reviews` table. It needed its own table because one product can have many reviews — a classic one-to-many relationship that cannot be represented as a simple column in the products table without data duplication. Each review also belongs to a specific customer, needs its own rating, text content, verification status, and timestamp. Storing reviews separately allows me to easily query "all reviews for a specific product" or "all reviews written by one customer" while maintaining referential integrity — if a product or customer is removed, their reviews are automatically removed as well.

## What did you learn about database design that you didn't expect?

I didn't expect how much a database schema is essentially a direct translation of business rules into code. Every `CHECK` constraint, foreign key relationship, and `ON DELETE` action is there to enforce a real-world rule — "you can't delete a product that has been ordered," "a rating must be between 1 and 5," "stock quantity can't be negative." Before this project I thought database design was mostly about organizing tables and columns, but now I see it's really about **protecting the truth** of the data. If the database doesn't enforce the rules, bad data will eventually get in, and bad data is worse than no data at all.
