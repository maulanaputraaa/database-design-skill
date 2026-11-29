# Relasi — 1:1, 1:N, N:N, Polimorfik, Soft Delete vs Hard Delete

## 1. Tiga kardinalitas

| Relasi | Implementasi | Contoh |
|---|---|---|
| **One-to-one (1:1)** | FK + `UNIQUE` pada FK (atau shared PK). Pakai hemat: pecah tabel untuk kolom besar yang jarang dipakai, atau untuk extension table sejati (shared parent + extension 1:1, mis. `vehicles` → `cars`/`trucks`). | `users(id)` ↔ `user_profiles(user_id UNIQUE REFERENCES users(id))` |
| **One-to-many (1:N)** | FK di sisi "many" | `customers(id)` ← `orders(customer_id)`; `authors` ← `posts(author_id)` |
| **Many-to-many (N:N)** | **Junction (join) table dengan composite PK `(a_id, b_id)` + dua FK + index pada FK kedua** — dan rancang sebagai entitas nyata sejak hari pertama, karena bisnis pasti segera minta `enrolled_at`, `grade`, `status`, `added_by` pada relasi itu sendiri | `students` ↔ `student_courses(student_id, course_id, enrolled_at, grade)` ↔ `courses`; `products` ↔ `product_categories` ↔ `categories`; `users` ↔ `user_roles` ↔ `roles` |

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

Jangan biarkan ORM menyembunyikan junction table sebagai `@ManyToMany` polos — kamu kehilangan kolom tambahan dan bisa kena write amplification (delete-all + re-insert-all saat satu penghapusan). Sumber: https://mike.tungdadev.com/blog/many-to-many (contoh JPA/Hibernate) dan https://www.aiwisdom.dev/learn/databases/schema-design (junction table dengan metadata)

## 2. Relasi polimorfik — hindari

```sql
-- ANTI-PATTERN: commentable_type + commentable_id
CREATE TABLE comments (id UUID PRIMARY KEY, body TEXT,
  commentable_type VARCHAR(50), -- 'Post' / 'Photo' / 'Video'
  commentable_id UUID);         -- TIDAK ADA foreign key yang mungkin
```

Kenapa merugikan (Bill Karwin, *SQL Antipatterns*, dikutip di sumber): tanpa FK → tanpa integritas referensial, tanpa `ON DELETE CASCADE` (orphan), join harus memilih tabel saat runtime (`UNION ALL` per tipe), tanpa type safety, otorisasi harus diturunkan ulang per tipe, dan `commentable_type` melenceng (`Invoice` vs `invoice` vs `Invoices`).

**Alternatif yang lebih baik:**

1. Tabel terpisah per parent: `post_comments(post_id FK)`, `photo_comments(photo_id FK)` — paling bersih.
2. **Exclusive arc:** satu nullable FK per kemungkinan parent + `CHECK` bahwa tepat satu terisi:
   ```sql
   CREATE TABLE comments (id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY, body TEXT,
     post_id BIGINT REFERENCES posts(id), photo_id BIGINT REFERENCES photos(id),
     CONSTRAINT chk_comment_target CHECK (
       (post_id IS NOT NULL)::int + (photo_id IS NOT NULL)::int = 1));
   ```
3. Junction table per parent yang berbagi satu baris parent `comments` (bila comment butuh identitas bersama).

Sumber: https://www.ack.ventures/blog/database-design-patterns-modern-apps · https://www.aiwisdom.dev/learn/databases/schema-design · https://tutorialscenter.com/postgresql/inheritance-and-table-design-patterns · https://www.mertozen.com/en/blog/polymorphic-association-yorum-ve-ek-dosyalari-birden-fazla-tabloya-baglamak · juga https://www.junaidshaukat.com/blog/database-design-guide (perbaikan yang sama di contoh WorkSync)

Catatan: sintaks `(post_id IS NOT NULL)::int` adalah PostgreSQL. Di MySQL, tulis `CHECK ((post_id IS NOT NULL) + (photo_id IS NOT NULL) = 1)` — MySQL memperlakukan boolean sebagai 1/0 dalam ekspresi aritmetika.

## 3. Soft delete vs hard delete

| | Soft delete (`deleted_at TIMESTAMPTZ` / `is_deleted`) | Hard delete (`DELETE`) |
|---|---|---|
| Kelebihan | Bisa dipulihkan; jejak audit; tidak merusak FK; "seperti apa tampilannya sebelum ini?" | Membebaskan storage; wajib untuk permintaan penghapusan GDPR; query tetap sederhana |
| Kekurangan | Setiap query harus memfilter `WHERE deleted_at IS NULL` (mudah lupa di join); tabel tumbuh selamanya; aturan unik harus mengabaikan baris terhapus | Tidak bisa dibatalkan; bisa orphan / merusak FK kecuali `CASCADE`/penanganan dirancang |
| Aturan | Pakai bila restore/audit penting; **pakai partial unique index** supaya baris terhapus tidak memblokir pemakaian ulang email-nya: `CREATE UNIQUE INDEX … ON users (email) WHERE deleted_at IS NULL` | Pakai bila data adalah liabilitas (privasi), storage penting, atau benar-benar tidak ada gunanya di masa depan; pertimbangkan arsipkan baris terhapus ke tabel arsip dulu |

Sumber: https://www.ack.ventures/blog/database-design-patterns-modern-apps · https://www.aiwisdom.dev/learn/databases/schema-design · https://tutorialscenter.com/postgresql/inheritance-and-table-design-patterns

**Catatan MySQL:** MySQL tidak punya partial index. Workaround untuk unique email yang mengabaikan baris terhapus adalah generated column — lihat `examples/ecommerce-mysql.sql`.
