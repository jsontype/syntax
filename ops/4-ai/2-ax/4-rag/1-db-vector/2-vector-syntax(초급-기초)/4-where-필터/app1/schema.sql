-- 다시 실행해도 되도록 먼저 지운다.
DROP TABLE IF EXISTS items;

-- 1. 일반 컬럼(category)을 추가한다. 벡터 컬럼과 한 테이블에 같이 둔다.
CREATE TABLE items (
  id bigserial PRIMARY KEY,
  name text NOT NULL,
  category text NOT NULL,
  embedding vector(3)
);

INSERT INTO items (name, category, embedding) VALUES
  ('사과',   '과일', '[0.9, 0.1, 0.0]'),
  ('바나나', '과일', '[0.8, 0.2, 0.1]'),
  ('강아지', '동물', '[0.1, 0.9, 0.1]'),
  ('고양이', '동물', '[0.2, 0.8, 0.0]'),
  ('자동차', '탈것', '[0.0, 0.1, 0.9]'),
  ('자전거', '탈것', '[0.1, 0.2, 0.8]'),
  ('말',     '동물', '[0.0, 0.6, 0.5]');

-- 2. 필터에 쓰는 컬럼에는 보통의 B-tree 인덱스를 건다.
CREATE INDEX idx_items_category ON items (category);
