-- 0007_phone: celular (spc_phone). Spec: docs/sp-capital-rp/specs/celular.md
CREATE TABLE IF NOT EXISTS phone_contacts (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  citizenid   CHAR(8)     NOT NULL,
  name        VARCHAR(32) NOT NULL,
  number      VARCHAR(16) NOT NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_phone_contacts (citizenid, number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS phone_messages (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  sender      VARCHAR(16)  NOT NULL,
  receiver    VARCHAR(16)  NOT NULL,
  body        VARCHAR(500) NOT NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  read_at     DATETIME NULL,
  PRIMARY KEY (id),
  KEY ix_phone_messages_receiver (receiver, created_at),
  KEY ix_phone_messages_sender (sender, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS phone_calls (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  caller      VARCHAR(16) NOT NULL,
  callee      VARCHAR(16) NOT NULL,
  answered    TINYINT(1)  NOT NULL DEFAULT 0,
  duration_s  INT UNSIGNED NOT NULL DEFAULT 0,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_phone_calls_caller (caller, created_at),
  KEY ix_phone_calls_callee (callee, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS phone_ads (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  citizenid   CHAR(8)      NOT NULL,
  number      VARCHAR(16)  NOT NULL,
  author      VARCHAR(66)  NOT NULL,
  title       VARCHAR(48)  NOT NULL,
  body        VARCHAR(300) NOT NULL,
  price       BIGINT NULL COMMENT 'centavos, opcional',
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at  DATETIME NOT NULL,
  PRIMARY KEY (id),
  KEY ix_phone_ads_expires (expires_at),
  KEY ix_phone_ads_owner (citizenid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
