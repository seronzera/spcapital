-- 0010_groups: grupos de governo dos personagens. Spec: docs/sp-capital-rp/specs/grupos-servico.md
CREATE TABLE IF NOT EXISTS character_groups (
  citizenid  CHAR(8)     NOT NULL,
  grp        VARCHAR(16) NOT NULL,
  grade      TINYINT UNSIGNED NOT NULL DEFAULT 0,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (citizenid, grp)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
