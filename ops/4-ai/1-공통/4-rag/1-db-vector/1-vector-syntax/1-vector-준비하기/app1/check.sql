-- 1. 확장을 켠다. (DB마다 한 번)
CREATE EXTENSION IF NOT EXISTS vector;

-- 2. 확장이 켜졌는지 확인한다.
SELECT extname, extversion FROM pg_extension WHERE extname = 'vector';

-- 3. vector 타입이 동작하는지 확인한다.
SELECT '[1,2,3]'::vector AS v;
