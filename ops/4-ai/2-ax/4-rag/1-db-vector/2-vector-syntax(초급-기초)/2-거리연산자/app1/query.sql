-- 1. <-> : L2 거리. 좌표상의 직선 거리
SELECT '[1,1,0]'::vector <-> '[2,2,0]'::vector AS l2;

-- 2. <=> : 코사인 거리. 방향이 얼마나 다른가 (길이는 보지 않는다)
SELECT '[1,1,0]'::vector <=> '[2,2,0]'::vector AS cosine;

-- 3. <#> : 내적. 부호가 뒤집혀서 나온다. (-1을 곱해야 실제 내적)
SELECT '[1,1,0]'::vector <#> '[2,2,0]'::vector AS neg_inner;

-- 4. 사과 [0.9,0.1,0.0] 에서 각 아이템까지의 거리를 세 가지로 본다.
SELECT name,
       round((embedding <-> '[0.9,0.1,0.0]')::numeric, 3) AS l2,
       round((embedding <=> '[0.9,0.1,0.0]')::numeric, 3) AS cosine,
       round((embedding <#> '[0.9,0.1,0.0]')::numeric, 3) AS neg_inner
FROM items
ORDER BY id;
