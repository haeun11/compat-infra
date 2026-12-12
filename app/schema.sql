-- 조회 기록. 생년월일은 저장하지 않고 조합을 구분하는 키만 남긴다. 시각은 UTC.
CREATE TABLE IF NOT EXISTS compat_history (
  id         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  created_at DATETIME(3)      NOT NULL,
  pair_key   CHAR(32)         NOT NULL,
  score      TINYINT UNSIGNED NOT NULL,
  cache_hit  BOOLEAN          NOT NULL,
  server     VARCHAR(64)      NOT NULL,
  INDEX idx_created_at (created_at)
) CHARACTER SET utf8mb4;
