-- 0014_business: empresas de jogador v1. Spec: docs/sp-capital-rp/specs/empresas.md
CREATE TABLE IF NOT EXISTS businesses (
  id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name             VARCHAR(48)  NOT NULL,
  type             VARCHAR(16)  NOT NULL,
  owner_citizenid  CHAR(8)      NOT NULL,
  account_id       BIGINT UNSIGNED NULL,
  x                DOUBLE NOT NULL,
  y                DOUBLE NOT NULL,
  z                DOUBLE NOT NULL,
  status           ENUM('pending','active','closed') NOT NULL DEFAULT 'pending',
  wages            JSON NULL,
  created_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_businesses_owner (owner_citizenid),
  CONSTRAINT fk_businesses_account FOREIGN KEY (account_id) REFERENCES bank_accounts (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS business_members (
  business_id  INT UNSIGNED NOT NULL,
  citizenid    CHAR(8) NOT NULL,
  grade        TINYINT UNSIGNED NOT NULL DEFAULT 0,
  hired_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (business_id, citizenid),
  KEY idx_business_members_cid (citizenid),
  CONSTRAINT fk_business_members_business FOREIGN KEY (business_id) REFERENCES businesses (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
