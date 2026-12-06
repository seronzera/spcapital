-- 0006_economy: economia inteligente, etapa E1 (preços dinâmicos, lojas, ICMS, indicadores)
-- Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9

-- Estado atual de cada produto (preço sem imposto e estoque da cidade)
CREATE TABLE IF NOT EXISTS economy_products (
  item        VARCHAR(32) NOT NULL,
  price_net   BIGINT NOT NULL COMMENT 'centavos, sem imposto',
  stock       INT NOT NULL,
  updated_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (item)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Parâmetros ajustáveis (ex.: icms.alimento = 7)
CREATE TABLE IF NOT EXISTS economy_settings (
  k           VARCHAR(48) NOT NULL,
  v           VARCHAR(255) NOT NULL,
  updated_by  VARCHAR(48) NULL,
  updated_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (k)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Cada venda das lojas
CREATE TABLE IF NOT EXISTS economy_sales (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  item          VARCHAR(32) NOT NULL,
  qty           SMALLINT UNSIGNED NOT NULL,
  shop          VARCHAR(32) NOT NULL,
  character_id  BIGINT UNSIGNED NOT NULL,
  unit_price    BIGINT NOT NULL COMMENT 'centavos, sem imposto',
  tax           BIGINT NOT NULL COMMENT 'centavos, total do imposto',
  total         BIGINT NOT NULL COMMENT 'centavos pagos (espécie arredonda para cima)',
  method        ENUM('card','cash') NOT NULL,
  ledger_tx     CHAR(26) NULL,
  created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_sales_item (item, created_at),
  KEY ix_sales_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Foto de preço por hora (guardada 30 dias)
CREATE TABLE IF NOT EXISTS economy_prices (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  item        VARCHAR(32) NOT NULL,
  price_net   BIGINT NOT NULL,
  stock       INT NOT NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_prices_item (item, created_at),
  KEY ix_prices_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Foto dos indicadores por hora
CREATE TABLE IF NOT EXISTS economy_indicators (
  id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  basket_index    DECIMAL(8,2) NOT NULL COMMENT 'Cesta Capital, base 100',
  inflation_24h   DECIMAL(7,2) NULL COMMENT '% em relação a 24 h atrás',
  m2_per_player   BIGINT NOT NULL COMMENT 'centavos em conta por personagem ativo (7 dias)',
  treasury        BIGINT NOT NULL COMMENT 'saldo da conta do Governo, centavos',
  mint_24h        BIGINT NOT NULL,
  sink_24h        BIGINT NOT NULL,
  active_players  INT NOT NULL,
  PRIMARY KEY (id),
  KEY ix_indicators_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
