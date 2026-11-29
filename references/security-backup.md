# Security and Backup — Least Privilege, Prepared Statements, Backup, Encryption

## 1. Least privilege

- **Never use the `root`/`postgres` superuser for the application.** Create one user per application/service with only the rights it needs, scoped to its database:
  ```sql
  -- MySQL
  CREATE USER 'app_user'@'%' IDENTIFIED BY '…'; -- prefer '%' + TLS / private network over 'localhost' only where appropriate
  GRANT SELECT, INSERT, UPDATE, DELETE ON myapp.* TO 'app_user'@'%';
  -- PostgreSQL
  CREATE ROLE app_user LOGIN PASSWORD '…';
  GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_user;
  -- a separate read-only role for reporting/BI, a separate migration (DDL) role used only by CI
  ```
- Separate roles: application (DML), migration (DDL, CI only), reporting (read-only), backup (read + `pg_dump`/`mysqldump` rights). Revoke `DROP`/`ALTER` from the application user. Audit privileged access; use SCRAM-SHA-256 auth (PG) and `mysql_secure_installation` (MySQL).

Source: https://fixthevuln.com/database-security.html · https://techkiz.com/en/tutorials/sql/security/ · https://www.astconsulting.in/blog/database/mysql-database-security-7

## 2. SQL injection — prepared statements

- **Never concatenate user input into SQL.** Use parameterized queries / prepared statements in every query — the DB separates SQL and data, so `' OR '1'='1` is treated as data.
  ```python
  # BAD (Python/psycopg2 style)
  cursor.execute(f"SELECT * FROM users WHERE username = '{username}'")
  # GOOD
  cursor.execute("SELECT * FROM users WHERE username = %s", (username,))
  ```
  Same in PHP/PDO, Node (placeholders `$1` / `?`), Java/JDBC. Add an ORM as a second layer, validate input types, and rely on least privilege so even a successful injection still cannot `DROP` a table.
- Also: do not put the DB on the public internet (firewall: PG 5432 / MySQL 3306 only from application hosts), require TLS (`sslmode=verify-full` for PG; `REQUIRE SSL` for MySQL users), rotate credentials, do not log sensitive values.

Source: https://fixthevuln.com/database-security.html · https://techkiz.com/en/tutorials/sql/security/ · https://victorhugosolis.com/posts/database-security-and-privacy-beginners-guide-protecting-sensitive-data/

## 3. Backup — mysqldump / pg_dump, PITR

| Type | Tool | Strengths | Limitations |
|---|---|---|---|
| **Logical** | `pg_dump` / `pg_restore`, `mysqldump`, MySQL Shell `util.dumpInstance()` | Portable across versions/platforms; restore a single table; human-readable SQL option; consistent snapshot (`pg_dump` runs in a single repeatable-read transaction; `mysqldump --single-transaction` for InnoDB) | Slow restore on large DBs (indexes rebuilt); point-in-time snapshot, **no PITR** |
| **Physical** | `pg_basebackup`, pgBackRest / Barman / WAL-G; Percona XtraBackup / `mariadb-backup` | Fast restore (copy files back); basis for PITR | Same major version/platform; a whole cluster, not one table |
| **Continuous / PITR** | PG WAL archiving (`wal_level=replica`, `archive_mode=on`, `archive_command`); MySQL binary log | Restore to the exact second before the mistaken `DELETE`/`DROP` | Archives must be set up *before* the incident; test restores |

```bash
# PostgreSQL — logical (custom format, parallel)
pg_dump -Fc -f myapp.dump myapp
pg_dump -Fd -j 4 -f myapp_dump_dir myapp
pg_restore -d myapp_restored -j 4 myapp.dump
pg_dumpall --globals-only > globals.sql   # roles, tablespaces

# PostgreSQL — PITR base + WAL (use pgBackRest/Barman/WAL-G in production, not hand-rolled cp)
pg_basebackup -D /backups/base -Ft -z -P
# postgresql.conf: wal_level=replica, archive_mode=on,
#   archive_command='pgbackrest --stanza=main archive-push %p'
# restore: base backup + recovery_target_time='2026-11-20 14:46:00'

# MySQL — logical (consistent for InnoDB)
mysqldump --single-transaction --routines --triggers mydb > backup.sql
mysqldump --all-databases > all.sql
# PITR: full backup + replay binary log with mysqlbinlog up to the target time
```

- **RPO / RTO:** a nightly dump alone gives an RPO up to 24 hours; base backup + continuous WAL/binlog gives an RPO of seconds–minutes. Set RPO/RTO per system, not per company.
- **A backup that has never been restored is only a hope:** schedule restore drills (restore to a scratch instance, run smoke queries), store backups encrypted + offsite / in a separate account & region, versioned and write-protected (object-lock). PG 17+ adds built-in incremental backup (`pg_basebackup --incremental` + `pg_combinebackup`).

Source: https://wired.wasql.com/articles/backup_restore · https://panelica.com/index.php/blog/database-backup-strategies-pg-dump-mysqldump-automation-disaster-recovery · https://kindatechnical.com/database/backup-strategies-disaster-recovery.html · http://dev.to/muhammadalimughal/saas-backup-disaster-recovery-rpo-rto-and-pitr-md5

## 4. Encryption at rest (and in transit)

- **In transit:** TLS for every connection (PG `sslmode=verify-full`; MySQL `REQUIRE SSL` / `--ssl-mode=REQUIRED`).
- **At rest:** full-disk/volume encryption (LUKS, cloud encrypted volume) is the baseline and protects stolen disks/snapshots/backups. Additionally: InnoDB tablespace encryption in MySQL (`ENCRYPTION='Y'` / `innodb_encrypt_tables`, TDE in MySQL Enterprise); PostgreSQL has no built-in TDE — use volume encryption, or column-level encryption with `pgcrypto` (`pgp_sym_encrypt()`) for specific sensitive fields; cloud managed offerings provide TDE as a setting. Also encrypt backups (`mysqldump … | openssl enc -aes-256-cbc`, `pg_dump … | gpg --symmetric`).
- Encryption at rest does **not** protect against an already-logged-in user or a successful SQL injection — the DB decrypts for any authorized query. That is what least privilege + prepared statements are for.

Source: https://fixthevuln.com/database-security.html · https://techkiz.com/en/tutorials/sql/security/ · https://victorhugosolis.com/posts/database-security-and-privacy-beginners-guide-protecting-sensitive-data/
