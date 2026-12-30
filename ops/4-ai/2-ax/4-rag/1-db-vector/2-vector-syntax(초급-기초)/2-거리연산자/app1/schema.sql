-- 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS items;

-- 1. 테이블 만든다. vector(차원 수) 컬럼을 둔다.
--    embedding의 세 칸은 [과일다움, 동물다움, 탈것다움] 이라고 약속한다.
CREATE TABLE items (
  id bigserial PRIMARY KEY,
  name text NOT NULL,
  embedding vector(3)
);

-- 2. 벡터 넣는다. '[a,b,c]' 모양의 문자열로 넣는다.
INSERT INTO items (name, embedding) VALUES
  ('사과',   '[0.9, 0.1, 0.0]'),
  ('바나나', '[0.8, 0.2, 0.1]'),
  ('강아지', '[0.1, 0.9, 0.1]'),
  ('고양이', '[0.2, 0.8, 0.0]'),
  ('자동차', '[0.0, 0.1, 0.9]'),
  ('자전거', '[0.1, 0.2, 0.8]'),
  ('말',     '[0.0, 0.6, 0.5]');
