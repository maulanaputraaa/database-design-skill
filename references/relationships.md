# Relationships — 1:1, 1:N, N:N, Polymorphic, Soft Delete vs Hard Delete

## 1. The three cardinalities

| Relationship | Implementation | Example |
|---|---|---|
| **One-to-one (1:1)** | FK + `UNIQUE` on the FK (or shared PK). Use sparingly: split a table for large, rarely used columns, or for a true extension table (shared parent + 1:1 extension, e.g. `vehicles` → `cars`/`trucks`). | `users(id)` ↔ `user_profiles(user_id UNIQUE REFERENCES users(id))` |
| **One-to-many (1:N)** | FK on the "many" side | `customers(id)` ← `orders(customer_id)`; `authors` ← `posts(author_id)` |
| **Many-to-many (N:N)** | **Junction (join) table with composite PK `(a_id, b_id)` + two FKs + index on the second FK** — and design it as a real entity from day one, because the business will soon ask for `enrolled_at`, `grade`, `status`, `added_by` on the relationship itself | `students` ↔ `student_courses(student_id, course_id, enrolled_at, grade)` ↔ `courses`; `products` ↔ `product_categories` ↔ `categories`; `users` ↔ `user_roles` ↔ `roles` |

```sql
CREATE TABLE student_courses (
  student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
  course_id  BIGINT NOT NULL REFERENCES courses(id)  ON DELETE CASCADE,
  enrolled_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  grade TEXT,
  PRIMARY KEY (student_id, course_id)
);
CREATE INDEX idx_student_courses_course ON student_courses (course_id);
```

Do not let the ORM hide the junction table as a plain `@ManyToMany` — you lose the extra columns and can hit write amplification (delete-all + re-insert-all on a single deletion). Source: https://mike.tungdadev.com/blog/many-to-many (JPA/Hibernate example) and https://www.aiwisdom.dev/learn/databases/schema-design (junction table with metadata)

## 2. Polymorphic relationships — avoid

```sql
-- ANTI-PATTERN: commentable_type + commentable_id
CREATE TABLE comments (id UUID PRIMARY KEY, body TEXT,
  commentable_type VARCHAR(50), -- 'Post' / 'Photo' / 'Video'
  commentable_id UUID);         -- NO foreign key is possible
```

Why it hurts (Bill Karwin, *SQL Antipatterns*, as quoted in the source): no FK → no referential integrity, no `ON DELETE CASCADE` (orphans), joins must pick the table at runtime (`UNION ALL` per type), no type safety, authorization must be re-derived per type, and `commentable_type` drifts (`Invoice` vs `invoice` vs `Invoices`).

**Better alternatives:**

1. Separate tables per parent: `post_comments(post_id FK)`, `photo_comments(photo_id FK)` — the cleanest.
2. **Exclusive arc:** one nullable FK per possible parent + `CHECK` that exactly one is filled:
   ```sql
   CREATE TABLE comments (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY, body TEXT,
     post_id BIGINT REFERENCES posts(id), photo_id BIGINT REFERENCES photos(id),
     CONSTRAINT chk_comment_target CHECK (
       (post_id IS NOT NULL)::int + (photo_id IS NOT NULL)::int = 1));
   ```
3. A junction table per parent sharing a single parent `comments` row (when a comment needs a shared identity).

Source: https://www.ack.ventures/blog/database-design-patterns-modern-apps · https://www.aiwisdom.dev/learn/databases/schema-design · https://tutorialscenter.com/postgresql/inheritance-and-table-design-patterns · https://www.mertozen.com/en/blog/polymorphic-association-yorum-ve-ek-dosyalari-birden-fazla-tabloya-baglamak · also https://www.junaidshaukat.com/blog/database-design-guide (the same fix in the WorkSync example)

Note: the syntax `(post_id IS NOT NULL)::int` is PostgreSQL. In MySQL, write `CHECK ((post_id IS NOT NULL) + (photo_id IS NOT NULL) = 1)` — MySQL treats booleans as 1/0 in arithmetic expressions.

## 3. Soft delete vs hard delete

| | Soft delete (`deleted_at TIMESTAMPTZ` / `is_deleted`) | Hard delete (`DELETE`) |
|---|---|---|
| Advantages | Can be restored; audit trail; does not break FKs; "what did this look like before?" | Frees storage; required for GDPR deletion requests; queries stay simple |
| Disadvantages | Every query must filter `WHERE deleted_at IS NULL` (easy to forget in joins); tables grow forever; uniqueness rules must ignore deleted rows | Cannot be undone; can orphan / break FKs unless `CASCADE`/handling is designed |
| Rule | Use when restore/audit matters; **use a partial unique index** so deleted rows do not block reuse of their email: `CREATE UNIQUE INDEX … ON users (email) WHERE deleted_at IS NULL` | Use when data is a liability (privacy), storage matters, or it is truly useless in the future; consider archiving deleted rows to an archive table first |

Source: https://www.ack.ventures/blog/database-design-patterns-modern-apps · https://www.aiwisdom.dev/learn/databases/schema-design · https://tutorialscenter.com/postgresql/inheritance-and-table-design-patterns

**MySQL note:** MySQL has no partial index. The workaround for a unique email that ignores deleted rows is a generated column — see `examples/ecommerce-mysql.sql`.
