-- 0016_zancudo_v2: visitas, registro das armas Xeno, líderes e estado global do Projeto ET
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §3, §9, §11, §15

-- Visita paga ao Fort Zancudo (R$ 1.000, 1 h ou até sair da base)
CREATE TABLE zancudo_visits (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  character_id  BIGINT UNSIGNED NOT NULL,
  tx_id         CHAR(26) NULL,
  started_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at    DATETIME NOT NULL,
  status        ENUM('active','expired','left','revoked') NOT NULL DEFAULT 'active',
  ended_at      DATETIME NULL,
  PRIMARY KEY (id),
  KEY ix_zancudo_visits_active (character_id, status),
  CONSTRAINT fk_zancudo_visits_character FOREIGN KEY (character_id) REFERENCES characters (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Registro global das armas alienígenas (máx. 10 comuns na cidade; 3 de líder por season, sem reposição)
CREATE TABLE xeno_weapons (
  serial        VARCHAR(16) NOT NULL,
  kind          ENUM('common','leader') NOT NULL,
  season        INT UNSIGNED NOT NULL DEFAULT 1,
  state         ENUM('with_npc','with_player','on_ground','in_vehicle','in_stash','seized','destroyed') NOT NULL,
  character_id  BIGINT UNSIGNED NULL,
  leader_slot   TINYINT UNSIGNED NULL,
  location      VARCHAR(64) NULL,
  state_since   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (serial),
  KEY ix_xeno_weapons_kind_state (season, kind, state),
  KEY ix_xeno_weapons_character (character_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Os 3 tronos: quem ocupa, se está vivo e qual arma carrega
CREATE TABLE zancudo_leaders (
  slot          TINYINT UNSIGNED NOT NULL,
  season        INT UNSIGNED NOT NULL DEFAULT 1,
  generation    INT UNSIGNED NOT NULL DEFAULT 1,
  status        ENUM('alive','dead','mourning','appointing') NOT NULL DEFAULT 'alive',
  weapon_serial VARCHAR(16) NULL,
  died_at       DATETIME NULL,
  appointed_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (slot)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Estado global (season atual, cerimônias pendentes etc.)
CREATE TABLE zancudo_state (
  k             VARCHAR(32) NOT NULL,
  v             VARCHAR(255) NOT NULL,
  updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (k)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Captura agora diz por que aconteceu e quem interroga
ALTER TABLE zancudo_captures
  ADD COLUMN reason ENUM('underground') NOT NULL DEFAULT 'underground' AFTER captured_by,
  ADD COLUMN night_started_at DATETIME NULL AFTER night,
  ADD COLUMN phase ENUM('scene','torture') NOT NULL DEFAULT 'scene' AFTER night_started_at;
