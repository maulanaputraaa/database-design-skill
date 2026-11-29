# Keamanan dan Backup — Least Privilege, Prepared Statement, Backup, Enkripsi

## 1. Least privilege

- **Jangan pernah pakai `root`/`postgres` superuser untuk aplikasi.** Buat satu user per aplikasi/service dengan hanya hak yang dibutuhkan, dibatasi pada database-nya:
  ```sql
  -- MySQL
  CREATE USER 'app_user'@'%' IDENTIFIED BY '…'; -- utamakan '%' + TLS / private network dibanding 'localhost' saja bila sesuai
  GRANT SELECT, INSERT, UPDATE, DELETE ON myapp.* TO 'app_user'@'%';
  -- PostgreSQL
  CREATE ROLE app_user LOGIN PASSWORD '…';
  GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_user;
  -- peran read-only terpisah untuk reporting/BI, peran migrasi (DDL) terpisah yang hanya dipakai CI
  ```
- Peran terpisah: aplikasi (DML), migrasi (DDL, khusus CI), reporting (read-only), backup (read + hak `pg_dump`/`mysqldump`). Cabut `DROP`/`ALTER` dari user aplikasi. Audit akses privileged; pakai auth SCRAM-SHA-256 (PG) dan `mysql_secure_installation` (MySQL).

Sumber: https://fixthevuln.com/database-security.html · https://techkiz.com/en/tutorials/sql/security/ · https://www.astconsulting.in/blog/database/mysql-database-security-7

## 2. SQL injection — prepared statement

- **Jangan pernah menggabungkan input user ke dalam SQL.** Pakai query berparameter / prepared statement di setiap query — DB memisahkan SQL dan data, sehingga `' OR '1'='1` diperlakukan sebagai data.
  ```python
  # BURUK (gaya Python/psycopg2)
  cursor.execute(f"SELECT * FROM users WHERE username = '{username}'")
  # BAIK
  cursor.execute("SELECT * FROM users WHERE username = %s", (username,))
  ```
  Sama di PHP/PDO, Node (placeholder `$1` / `?`), Java/JDBC. Tambah ORM sebagai lapisan kedua, validasi tipe input, dan andalkan least-privilege supaya injeksi yang berhasil pun tetap tidak bisa `DROP` tabel.
- Juga: jangan taruh DB di internet publik (firewall: PG 5432 / MySQL 3306 hanya dari host aplikasi), wajib TLS (`sslmode=verify-full` untuk PG; `REQUIRE SSL` untuk user MySQL), rotasi kredensial, jangan log nilai sensitif.

Sumber: https://fixthevuln.com/database-security.html · https://techkiz.com/en/tutorials/sql/security/ · https://victorhugosolis.com/posts/database-security-and-privacy-beginners-guide-protecting-sensitive-data/

## 3. Backup — mysqldump / pg_dump, PITR

| Jenis | Tool | Kekuatan | Batasan |
|---|---|---|---|
| **Logical** | `pg_dump` / `pg_restore`, `mysqldump`, MySQL Shell `util.dumpInstance()` | Portabel lintas versi/platform; restore satu tabel; opsi SQL yang bisa dibaca manusia; snapshot konsisten (`pg_dump` jalan dalam satu transaksi repeatable-read; `mysqldump --single-transaction` untuk InnoDB) | Restore lambat di DB besar (index dibangun ulang); snapshot satu momen, **tanpa PITR** |
| **Physical** | `pg_basebackup`, pgBackRest / Barman / WAL-G; Percona XtraBackup / `mariadb-backup` | Restore cepat (salin file kembali); dasar untuk PITR | Versi mayor/platform yang sama; satu cluster utuh, bukan satu tabel |
| **Continuous / PITR** | Arsip WAL PG (`wal_level=replica`, `archive_mode=on`, `archive_command`); binary log MySQL | Restore ke detik persis sebelum `DELETE`/`DROP` yang salah | Arsip harus disiapkan *sebelum* insiden; uji restore |

```bash
# PostgreSQL — logical (format custom, paralel)
pg_dump -Fc -f myapp.dump myapp
pg_dump -Fd -j 4 -f myapp_dump_dir myapp
pg_restore -d myapp_restored -j 4 myapp.dump
pg_dumpall --globals-only > globals.sql   # role, tablespace

# PostgreSQL — PITR base + WAL (pakai pgBackRest/Barman/WAL-G di produksi, bukan cp buatan tangan)
pg_basebackup -D /backups/base -Ft -z -P
# postgresql.conf: wal_level=replica, archive_mode=on,
#   archive_command='pgbackrest --stanza=main archive-push %p'
# restore: base backup + recovery_target_time='2026-11-20 14:46:00'

# MySQL — logical (konsisten untuk InnoDB)
mysqldump --single-transaction --routines --triggers mydb > backup.sql
mysqldump --all-databases > all.sql
# PITR: full backup + replay binary log dengan mysqlbinlog sampai waktu target
```

- **RPO / RTO:** dump malam saja memberi RPO sampai 24 jam; base backup + WAL/binlog kontinu memberi RPO detik–menit. Tentukan RPO/RTO per sistem, bukan per perusahaan.
- **Backup yang belum pernah di-restore hanyalah harapan:** jadwalkan latihan restore (restore ke instance scratch, jalankan smoke query), simpan backup terenkripsi + offsite / akun & region terpisah, berversi dan write-protected (object-lock). PG 17+ menambah backup incremental bawaan (`pg_basebackup --incremental` + `pg_combinebackup`).

Sumber: https://wired.wasql.com/articles/backup_restore · https://panelica.com/index.php/blog/database-backup-strategies-pg-dump-mysqldump-automation-disaster-recovery · https://kindatechnical.com/database/backup-strategies-disaster-recovery.html · http://dev.to/muhammadalimughal/saas-backup-disaster-recovery-rpo-rto-and-pitr-md5

## 4. Enkripsi at rest (dan in transit)

- **In transit:** TLS untuk setiap koneksi (PG `sslmode=verify-full`; MySQL `REQUIRE SSL` / `--ssl-mode=REQUIRED`).
- **At rest:** enkripsi full-disk/volume (LUKS, cloud encrypted volume) adalah baseline dan melindungi disk/snapshot/backup yang dicuri. Tambahan: enkripsi tablespace InnoDB MySQL (`ENCRYPTION='Y'` / `innodb_encrypt_tables`, TDE di MySQL Enterprise); PostgreSQL tidak punya TDE bawaan — pakai enkripsi volume, atau enkripsi level kolom dengan `pgcrypto` (`pgp_sym_encrypt()`) untuk field sensitif tertentu; cloud managed menawarkan TDE sebagai pengaturan. Enkripsi backup juga (`mysqldump … | openssl enc -aes-256-cbc`, `pg_dump … | gpg --symmetric`).
- Enkripsi at rest **tidak** melindungi dari user yang sudah login atau injeksi SQL yang berhasil — DB mendekripsi untuk query apa pun yang terotorisasi. Untuk itulah ada least-privilege + prepared statement.

Sumber: https://fixthevuln.com/database-security.html · https://techkiz.com/en/tutorials/sql/security/ · https://victorhugosolis.com/posts/database-security-and-privacy-beginners-guide-protecting-sensitive-data/
