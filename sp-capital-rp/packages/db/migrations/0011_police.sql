-- 0011_police: ficha criminal e multas. Spec: docs/sp-capital-rp/specs/policia-mdt.md §6
CREATE TABLE IF NOT EXISTS criminal_records (
  id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  citizenid       CHAR(8)      NOT NULL,
  charges         JSON         NOT NULL COMMENT 'artigos do penal-code.json',
  modifiers       JSON         NULL,
  sentence_months SMALLINT UNSIGNED NOT NULL,
  fine            BIGINT       NOT NULL COMMENT 'centavos',
  fine_paid       TINYINT(1)   NOT NULL DEFAULT 0,
  officer_cid     CHAR(8)      NOT NULL,
  created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_criminal_records_cid (citizenid, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS fines (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  citizenid   CHAR(8)      NOT NULL,
  plate       VARCHAR(8)   NULL,
  reason      VARCHAR(120) NOT NULL,
  amount      BIGINT       NOT NULL COMMENT 'centavos',
  points      TINYINT UNSIGNED NOT NULL DEFAULT 0,
  issuer_cid  CHAR(8)      NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  paid_at     DATETIME NULL,
  PRIMARY KEY (id),
  KEY ix_fines_cid (citizenid, paid_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
