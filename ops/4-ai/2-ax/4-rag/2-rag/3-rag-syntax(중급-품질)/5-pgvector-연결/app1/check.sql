-- 색인이 들어갔는지 확인한다. 청크의 앞 12글자와 벡터의 차원 수를 본다.
SELECT id, left(content, 12) AS content, vector_dims(embedding) AS dims FROM chunks ORDER BY id;
