# Normalization — 1NF, 2NF, 3NF, BCNF, and When to Denormalize

**Definition:** organizing columns/tables to reduce redundancy and update/insert/delete anomalies, by splitting large tables and defining relationships. Target **3NF as the default for OLTP**; 4NF/5NF are rarely needed in application schemas.

## Normal forms

| Form | Rule (one line) | Violation → fix |
|---|---|---|
| **1NF** | Every cell atomic (one value), no repeating groups, each row unique (PK) | `orders(products='Apples, Bananas')` → one row per product, or an `order_items` table with composite PK `(order_id, product_name)` |
| **2NF** | Already 1NF + every non-key attribute depends on the **whole** PK (no partial dependency) | `(student_id, course_id) → course_name, instructor` — `course_name` depends only on `course_id` → split into `students`, `courses`, `enrollments(student_id, course_id, grade)` |
| **3NF** | Already 2NF + no transitive dependency (non-key attributes depend only on the PK) | `employees(employee_id, department_id, department_name)` — `department_name` depends on `department_id`, not on the employee → split into `departments(department_id, department_name)` |
| **BCNF** | Stricter 3NF: **every determinant is a candidate key** | Classic case: `course/instructor` — one instructor teaches one course but one course can have many instructors; 3NF can still store anomalies. Decompose so the determinant (`instructor → course`) becomes a key. In practice: if a non-key column determines another column, split it out. |

Practical examples from the sources:

- **1NF:** `OrderID | Customer | Products='Apples, Bananas, Oranges'` → split into one row per product. Source: https://guides.visual-paradigm.com/a-comprehensive-guide-to-database-normalization-with-examples/
- **2NF:** `order_details(order_id, product_id, product_name, product_price, quantity)` — `product_name/price` depend only on `product_id` → move them to `products`. Source: https://tutorials.dodatech.com/databases/database-normalization/
- **3NF:** the `employees → departments` example above. Source: https://www.codevra.org/sql/sql-normalization-forms-bcnf — which also warns: "A single-column surrogate primary key does not magically erase dependencies involving other candidate keys. Analyze the actual business determinants."
- Full 0NF→1NF→2NF→3NF→BCNF example with SQL: https://www.irc-coding.de/en/database-normalization-1nf-2nf-3nf-bcnf/

## Anomalies to recognize

- **Update anomaly** — renaming a category must be done in every order row.
- **Insert anomaly** — a category cannot be added without a product.
- **Delete anomaly** — deleting the last product also deletes its category.

Source: https://tutorials.dodatech.com/databases/database-normalization/

## When denormalization is justified

> "Normalize first. Then, when a query is slow, work through the cheaper fixes — in this order: 1) read the execution plan, 2) add the index (incl. covering), 3) fix the query, 4) update statistics, 5) cache the result, 6) materialise the view. Only when those are exhausted… does changing the schema become the right move." — https://sameralqaisi.me/databases/foundations/when-to-denormalize/

**Fix order before denormalizing (must be worked through first):** read the execution plan → add an index (including covering) → fix the query → update statistics → cache the result → materialised view. Only then change the schema.

Legitimate reasons to denormalize (consensus across sources):

1. **A measured read bottleneck** — a dashboard aggregating 50 million rows on every load; a hot read path dominated by JOIN cost with reads far outnumbering writes (~10:1+). "Denormalize for a measured bottleneck and a stable query shape, not because joins make you uncomfortable." — https://www.devx.com/enterprise-zone/when-to-denormalize-your-database-for-performance/
2. **Storing history** — an invoice row must store the price *at the time of sale*; the product's current price is a different fact. This is not redundancy — these are two facts.
3. **Crossing a boundary** — data from another service/DB cannot be JOINed; store a local copy.
4. **Hot counters/aggregates** — `counter_cache` / `shipments_count`, `orders_count`, latest-status columns maintained at write time.

**Safest techniques first:** generated column (the DB maintains the copy) → materialised view (the DB maintains it; PG `REFRESH MATERIALIZED VIEW CONCURRENTLY`) → trigger / atomic `SET count = count + 1` → application-level synchronization (highest drift risk). Always answer: *what keeps the two copies the same?* If you cannot answer, that is not an optimization — it is two versions of the truth. Track drift (reconciliation job / `reset_counters`).

Sources: https://sameralqaisi.me/databases/foundations/when-to-denormalize/ · https://www.devx.com/enterprise-zone/when-to-denormalize-your-database-for-performance/ · https://codelit.io/blog/database-denormalization-patterns · https://dev.to/danewu/youve-tuned-the-queries-and-its-still-slow-now-change-the-data-model-41ah (counter_cache, including its drift caveats with `update_all`/`delete_all`/raw SQL)
