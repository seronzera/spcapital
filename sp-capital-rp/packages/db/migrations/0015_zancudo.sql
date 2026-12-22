-- 0015_zancudo: capturas (interrogatório) e pistas do Projeto ET
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §9

CREATE TABLE zancudo_captures (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  character_id  BIGINT UNSIGNED NOT NULL,
  captured_by   ENUM('alien','army') NOT NULL,
  night         TINYINT UNSIGNED NOT NULL DEFAULT 1,
  status        ENUM('active','paid','died','released','escaped_staff') NOT NULL DEFAULT 'active',
  created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ended_at      DATETIME NULL,
  PRIMARY KEY (id),
  KEY ix_zancudo_captures_active (character_id, status),
  CONSTRAINT fk_zancudo_captures_character FOREIGN KEY (character_id) REFERENCES characters (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE zancudo_clues (
  character_id  BIGINT UNSIGNED NOT NULL,
  clue_id       VARCHAR(32) NOT NULL,
  found_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (character_id, clue_id),
  CONSTRAINT fk_zancudo_clues_character FOREIGN KEY (character_id) REFERENCES characters (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
