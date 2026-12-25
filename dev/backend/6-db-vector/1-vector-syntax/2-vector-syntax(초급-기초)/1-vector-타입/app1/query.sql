-- 3. 벡터 읽는다. 보통 컬럼처럼 나온다.
SELECT id, name, embedding FROM items ORDER BY id;

-- 4. 차원 수를 확인한다.
SELECT name, vector_dims(embedding) AS dims FROM items ORDER BY id LIMIT 2;

-- 5. 차원이 다른 벡터를 넣어 본다. 3차원 컬럼에 2차원을 넣으면 에러가 난다.
INSERT INTO items (name, embedding) VALUES ('오류', '[0.5, 0.5]');
