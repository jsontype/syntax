-- 3. 필터 없이 찾는다. "탈것 같은 것" = [0,0,1]
SELECT name, category FROM items ORDER BY embedding <=> '[0,0,1]' LIMIT 2;

-- 4. WHERE로 범위를 좁힌 다음, 그 안에서 가까운 순서로 뽑는다. (동물 중에서만)
SELECT name, category FROM items
WHERE category = '동물'
ORDER BY embedding <=> '[0,0,1]'
LIMIT 2;

-- 5. GROUP BY도 그대로 된다. 카테고리마다 [0,0,1]에 가장 가까운 거리
SELECT category, round(min(embedding <=> '[0,0,1]')::numeric, 3) AS nearest
FROM items
GROUP BY category
ORDER BY nearest;
