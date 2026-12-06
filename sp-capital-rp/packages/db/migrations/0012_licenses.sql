-- 0012_licenses: CNH (DETRAN v1). Spec: docs/sp-capital-rp/specs/detran-sistema.md §6
CREATE TABLE IF NOT EXISTS licenses (
  citizenid   CHAR(8)     NOT NULL,
  category    VARCHAR(8)  NOT NULL,
  status      ENUM('theory','valid','suspended','revoked') NOT NULL,
  number      CHAR(11)    NULL,
  issued_at   DATETIME    NULL,
  updated_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (citizenid, category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS driving_exams (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  citizenid   CHAR(8)     NOT NULL,
  category    VARCHAR(8)  NOT NULL,
  kind        ENUM('theory','practical') NOT NULL,
  passed      TINYINT(1)  NOT NULL,
  score       TINYINT UNSIGNED NULL,
  faults      JSON        NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_driving_exams_cid (citizenid, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
