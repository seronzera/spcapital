-- 0009_jobs: progresso nos empregos livres. Spec: docs/sp-capital-rp/specs/empregos.md
CREATE TABLE IF NOT EXISTS job_progress (
  citizenid  CHAR(8)     NOT NULL,
  job        VARCHAR(24) NOT NULL,
  xp         INT UNSIGNED NOT NULL DEFAULT 0,
  tasks      INT UNSIGNED NOT NULL DEFAULT 0,
  earned     BIGINT NOT NULL DEFAULT 0 COMMENT 'centavos',
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (citizenid, job)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
