# Normalisasi — 1NF, 2NF, 3NF, BCNF, dan Kapan Denormalisasi

**Definisi:** mengatur kolom/tabel untuk mengurangi redundansi dan anomali update/insert/delete, dengan memecah tabel besar dan mendefinisikan relasi. Target **3NF sebagai default untuk OLTP**; 4NF/5NF jarang dibutuhkan di skema aplikasi.

## Bentuk normal

| Bentuk | Aturan (satu baris) | Pelanggaran → perbaikan |
|---|---|---|
| **1NF** | Setiap sel atomik (satu nilai), tanpa repeating group, tiap baris unik (PK) | `orders(products='Apples, Bananas')` → satu baris per produk, atau tabel `order_items` dengan composite PK `(order_id, product_name)` |
| **2NF** | Sudah 1NF + setiap atribut non-key bergantung pada **seluruh** PK (tanpa partial dependency) | `(student_id, course_id) → course_name, instructor` — `course_name` hanya bergantung pada `course_id` → pecah jadi `students`, `courses`, `enrollments(student_id, course_id, grade)` |
| **3NF** | Sudah 2NF + tanpa transitive dependency (atribut non-key hanya bergantung pada PK) | `employees(employee_id, department_id, department_name)` — `department_name` bergantung pada `department_id`, bukan karyawan → pecah jadi `departments(department_id, department_name)` |
| **BCNF** | 3NF yang lebih ketat: **setiap determinant adalah candidate key** | Kasus klasik: `course/instructor` — satu instruktur mengajar satu course tapi satu course bisa punya banyak instruktur; 3NF masih bisa menyimpan anomali. Dekomposisi supaya determinant (`instructor → course`) menjadi key. Praktiknya: bila kolom non-key menentukan kolom lain, pecah keluar. |

Contoh praktis dari sumber:

- **1NF:** `OrderID | Customer | Products='Apples, Bananas, Oranges'` → pisah jadi baris per produk. Sumber: https://guides.visual-paradigm.com/a-comprehensive-guide-to-database-normalization-with-examples/
- **2NF:** `order_details(order_id, product_id, product_name, product_price, quantity)` — `product_name/price` hanya bergantung pada `product_id` → pindah ke `products`. Sumber: https://tutorials.dodatech.com/databases/database-normalization/
- **3NF:** contoh `employees → departments` di atas. Sumber: https://www.codevra.org/sql/sql-normalization-forms-bcnf — juga memperingatkan: "A single-column surrogate primary key does not magically erase dependencies involving other candidate keys. Analyze the actual business determinants."
- Contoh lengkap 0NF→1NF→2NF→3NF→BCNF dengan SQL: https://www.irc-coding.de/en/database-normalization-1nf-2nf-3nf-bcnf/

## Anomali yang harus dikenali

- **Update anomaly** — ganti nama kategori harus dilakukan di setiap baris order.
- **Insert anomaly** — tidak bisa menambah kategori tanpa produk.
- **Delete anomaly** — menghapus produk terakhir ikut menghapus kategorinya.

Sumber: https://tutorials.dodatech.com/databases/database-normalization/

## Kapan denormalisasi dibenarkan

> "Normalize first. Then, when a query is slow, work through the cheaper fixes — in this order: 1) read the execution plan, 2) add the index (incl. covering), 3) fix the query, 4) update statistics, 5) cache the result, 6) materialise the view. Only when those are exhausted… does changing the schema become the right move." — https://sameralqaisi.me/databases/foundations/when-to-denormalize/

**Urutan perbaikan sebelum denormalisasi (wajib dilalui dulu):** baca execution plan → tambah index (termasuk covering) → perbaiki query → update statistik → cache hasil → materialised view. Baru setelah itu ubah skema.

Alasan denormalisasi yang sah (konsensus lintas sumber):

1. **Bottleneck read yang terukur** — dashboard yang mengagregasi 50 juta baris di setiap load; hot read path yang didominasi biaya JOIN dan read jauh lebih banyak dari write (~10:1+). "Denormalize for a measured bottleneck and a stable query shape, not because joins make you uncomfortable." — https://www.devx.com/enterprise-zone/when-to-denormalize-your-database-for-performance/
2. **Menyimpan sejarah** — baris invoice harus menyimpan harga *saat penjualan*; harga produk saat ini adalah fakta yang berbeda. Ini bukan redundansi — ini dua fakta.
3. **Melewati batas (boundary)** — data dari service/DB lain tidak bisa di-JOIN; simpan salinan lokal.
4. **Counter/agregat panas** — `counter_cache` / `shipments_count`, `orders_count`, kolom status terbaru yang dirawat saat write.

**Teknik paling aman dulu:** generated column (DB yang merawat salinannya) → materialised view (DB yang merawatnya; PG `REFRESH MATERIALIZED VIEW CONCURRENTLY`) → trigger / atomic `SET count = count + 1` → sinkronisasi di level aplikasi (risiko drift paling tinggi). Selalu jawab: *apa yang menjaga kedua salinan tetap sama?* Kalau tidak bisa menjawab, itu bukan optimasi — itu dua versi kebenaran. Lacak drift (reconciliation job / `reset_counters`).

Sumber: https://sameralqaisi.me/databases/foundations/when-to-denormalize/ · https://www.devx.com/enterprise-zone/when-to-denormalize-your-database-for-performance/ · https://codelit.io/blog/database-denormalization-patterns · https://dev.to/danewu/youve-tuned-the-queries-and-its-still-slow-now-change-the-data-model-41ah (counter_cache, termasuk caveat drift-nya dengan `update_all`/`delete_all`/raw SQL)
