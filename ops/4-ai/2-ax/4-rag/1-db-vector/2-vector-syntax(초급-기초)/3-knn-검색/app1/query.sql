-- 1. 거리로 정렬한다. → 2. 위에서 k개를 자른다. (k-NN : k Nearest Neighbors)
--    "과일 같은 것" = [1,0,0] 에 가까운 순서로 3개
SELECT name, embedding FROM items ORDER BY embedding <=> '[1,0,0]' LIMIT 3;

-- 3. 거리를 유사도로 바꿔서 같이 본다. (코사인 유사도 = 1 - 코사인 거리)
SELECT name, round((1 - (embedding <=> '[1,0,0]'))::numeric, 3) AS similarity
FROM items
ORDER BY embedding <=> '[1,0,0]'
LIMIT 3;

-- 4. 질문 벡터를 바꿔 본다. "탈 수 있는 동물" = [0, 0.5, 0.5]
SELECT name, round((1 - (embedding <=> '[0,0.5,0.5]'))::numeric, 3) AS similarity
FROM items
ORDER BY embedding <=> '[0,0.5,0.5]'
LIMIT 3;

-- 5. 개수 대신 거리로 자른다. 충분히 가까운 것만 남긴다.
SELECT name FROM items
WHERE embedding <=> '[1,0,0]' < 0.1
ORDER BY embedding <=> '[1,0,0]';
