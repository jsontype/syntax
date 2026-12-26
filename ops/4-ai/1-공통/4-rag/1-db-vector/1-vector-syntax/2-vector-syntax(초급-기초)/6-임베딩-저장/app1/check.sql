-- 4. 저장된 것을 확인한다. 벡터는 길어서 차원 수만 본다.
SELECT id, category, content, vector_dims(embedding) AS dims FROM docs ORDER BY id;
