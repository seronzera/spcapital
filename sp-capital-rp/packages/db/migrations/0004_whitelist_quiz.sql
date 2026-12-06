-- 0004 — Prova de whitelist (spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §3.2)

CREATE TABLE whitelist_quiz_sessions (
  id                BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  discord_id        VARCHAR(32) NOT NULL,
  questions         JSON NOT NULL,              -- [{ "id": "q_x", "order": [2,0,3,1] }] — ordem das alternativas mostrada
  answers           JSON NOT NULL,              -- índices escolhidos (na ordem mostrada)
  current_index     TINYINT UNSIGNED NOT NULL DEFAULT 0,
  question_shown_at DATETIME(3) NOT NULL,
  status            ENUM('in_progress','passed','failed','timeout') NOT NULL DEFAULT 'in_progress',
  score             TINYINT UNSIGNED NULL,
  essential_wrong   TINYINT UNSIGNED NULL,
  started_at        DATETIME(3) NOT NULL,
  expires_at        DATETIME(3) NOT NULL,
  finished_at       DATETIME(3) NULL,
  retry_after       DATETIME(3) NULL,
  application_id    BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  KEY ix_quiz_discord (discord_id, started_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE whitelist_applications
  ADD COLUMN quiz_session_id      BIGINT UNSIGNED NULL AFTER answers,
  ADD COLUMN quiz_score           TINYINT UNSIGNED NULL AFTER quiz_session_id,
  ADD COLUMN quiz_essential_wrong TINYINT UNSIGNED NULL AFTER quiz_score;
