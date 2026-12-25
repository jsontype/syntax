-- 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS big_items;

-- 1. 32차원 벡터 컬럼을 가진 테이블을 만든다.
CREATE TABLE big_items (
  id bigserial PRIMARY KEY,
  category text NOT NULL,
  embedding vector(32)
);

-- 2. 랜덤 벡터 1만 건을 넣는다. (인덱스의 효과는 데이터가 많아야 보인다)
--    setseed : 다시 실행해도 같은 랜덤 값이 나오게 한다.
--    category : 100건 중 1건만 'rare', 나머지는 'common' (뒤의 필터 단계에서 쓴다)
SELECT setseed(0.42);

INSERT INTO big_items (category, embedding)
SELECT
  CASE WHEN i % 100 = 0 THEN 'rare' ELSE 'common' END,
  (SELECT array_agg(random()) FROM generate_series(1, 32) WHERE i = i)::vector(32)
FROM generate_series(1, 10000) AS i;

-- 3. 통계를 갱신한다. planner가 row 수를 알아야 실행 계획을 제대로 세운다.
ANALYZE big_items;
