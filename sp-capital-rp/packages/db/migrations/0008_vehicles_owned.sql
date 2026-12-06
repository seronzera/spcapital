-- 0008_vehicles_owned: carros de jogador (concessionária, garagens, pátio). Spec: docs/sp-capital-rp/specs/veiculos.md §6
ALTER TABLE vehicles
  ADD COLUMN IF NOT EXISTS renavam CHAR(11) NULL AFTER plate,
  ADD COLUMN IF NOT EXISTS stolen TINYINT(1) NOT NULL DEFAULT 0 AFTER state,
  ADD UNIQUE KEY IF NOT EXISTS uq_vehicles_renavam (renavam);
