-- 0013_housing: imóveis v1. Spec: docs/sp-capital-rp/specs/imoveis.md
CREATE TABLE IF NOT EXISTS properties (
  id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
  label            VARCHAR(64)  NOT NULL,
  tier             ENUM('low','medium') NOT NULL,
  x                DOUBLE NOT NULL,
  y                DOUBLE NOT NULL,
  z                DOUBLE NOT NULL,
  h                DOUBLE NOT NULL DEFAULT 0,
  owner_citizenid  CHAR(8) NULL,
  mode             ENUM('owned','rented') NULL,
  rented_until     DATETIME NULL,
  created_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_properties_owner (owner_citizenid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS property_keys (
  property_id  INT UNSIGNED NOT NULL,
  citizenid    CHAR(8) NOT NULL,
  created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (property_id, citizenid),
  KEY idx_property_keys_cid (citizenid),
  CONSTRAINT fk_property_keys_property FOREIGN KEY (property_id) REFERENCES properties (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- imóveis de exemplo (coordenadas a conferir no jogo; a staff cria outros com /imovel criar)
INSERT INTO properties (id, label, tier, x, y, z, h) VALUES
  (1, 'Integrity Way — apto 11', 'medium', -47.3, -585.9, 37.95, 70.0),
  (2, 'Integrity Way — apto 12', 'medium', -47.3, -585.9, 37.95, 70.0),
  (3, 'Integrity Way — apto 21', 'medium', -47.3, -585.9, 37.95, 70.0),
  (4, 'Del Perro Heights — apto 7', 'medium', -1447.1, -537.8, 34.74, 210.0),
  (5, 'Del Perro Heights — apto 8', 'medium', -1447.1, -537.8, 34.74, 210.0),
  (6, 'Motel Rosa — quarto 1', 'low', 313.3, -225.8, 54.2, 160.0),
  (7, 'Motel Rosa — quarto 2', 'low', 313.3, -225.8, 54.2, 160.0),
  (8, 'Motel Rosa — quarto 3', 'low', 313.3, -225.8, 54.2, 160.0)
ON DUPLICATE KEY UPDATE id = id;
