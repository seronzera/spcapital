-- 0005_vehicle_rentals: locadora do aeroporto
-- Spec: docs/sp-capital-rp/specs/locadora.md

CREATE TABLE IF NOT EXISTS vehicle_rentals (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  character_id  BIGINT UNSIGNED NOT NULL,
  model         VARCHAR(32) NOT NULL,
  plate         CHAR(8) NOT NULL,
  hours         TINYINT UNSIGNED NOT NULL,
  price         BIGINT NOT NULL COMMENT 'centavos',
  ledger_tx     CHAR(26) NULL COMMENT 'ULID da ledger_tx',
  started_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ends_at       DATETIME NOT NULL,
  ended_at      DATETIME NULL,
  end_reason    ENUM('returned','expired','destroyed','dropped') NULL,
  PRIMARY KEY (id),
  KEY ix_rentals_character (character_id, ended_at),
  KEY ix_rentals_open (ended_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
