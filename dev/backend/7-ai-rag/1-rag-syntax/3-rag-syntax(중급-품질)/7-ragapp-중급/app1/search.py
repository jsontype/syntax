import math
from collections import Counter

import psycopg
from fastembed import TextEmbedding

DB_URL = "postgresql://postgres:secret@localhost:5433/postgres"

model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")

# 1. 키워드 검색에 쓸 청크를 DB에서 한 번 읽어 온다. {id: (출처, 내용)}
with psycopg.connect(DB_URL) as conn:
    chunks = {id: (source, content) for id, source, content in conn.execute("SELECT id, source, content FROM chunks ORDER BY id").fetchall()}


# 2. 키워드 검색 준비 : 두 글자씩 잘라서 토큰으로 쓴다. 출처도 같이 넣어서 "AX-300" 이라는 글자로도 찾게 한다.
def tokenize(text):
    tokens = []
    for word in text.lower().split():
        word = "".join(ch for ch in word if ch.isalnum())
        tokens += [word[i : i + 2] for i in range(len(word) - 1)] or [word]
    return [token for token in tokens if token]


chunk_tokens = {id: tokenize(f"{source} {content}") for id, (source, content) in chunks.items()}
df = Counter(token for tokens in chunk_tokens.values() for token in set(tokens))
avg_len = sum(len(tokens) for tokens in chunk_tokens.values()) / len(chunks)


# 3. 벡터 검색 : DB가 한다. source 를 주면 그 문서 안에서만 찾는다. 청크 id 를 가까운 순으로 돌려준다.
def vector_search(conn, question, source=None, limit=10):
    vector = str(next(iter(model.embed([question]))).tolist())
    where = "WHERE source = %s" if source else ""
    params = ([source] if source else []) + [vector, limit]
    rows = conn.execute(f"SELECT id FROM chunks {where} ORDER BY embedding <=> %s::vector LIMIT %s", params).fetchall()
    return [id for (id,) in rows]


# 4. 키워드 검색(BM25) : 파이썬에서 한다. 겹치는 토큰이 없는 청크는 결과에 넣지 않는다.
def keyword_search(question, source=None, k1=1.5, b=0.75):
    scores = {}
    for id, tokens in chunk_tokens.items():
        if source and chunks[id][0] != source:
            continue
        tf = Counter(tokens)
        score = 0.0
        for token in set(tokenize(question)):
            if token in tf:
                idf = math.log(1 + (len(chunks) - df[token] + 0.5) / (df[token] + 0.5))
                score += idf * tf[token] * (k1 + 1) / (tf[token] + k1 * (1 - b + b * len(tokens) / avg_len))
        if score > 0:
            scores[id] = score
    return sorted(scores, key=scores.get, reverse=True)


# 5. hybrid(RRF) : 두 검색의 순위를 합쳐서 청크 id 를 돌려준다.
def hybrid_search(conn, question, source=None):
    scores = Counter()
    for ids in (vector_search(conn, question, source), keyword_search(question, source)):
        for rank, id in enumerate(ids, 1):
            scores[id] += 1 / (60 + rank)
    return [id for id, score in scores.most_common()]


# 6. 앱이 부르는 검색 : hybrid 로 찾아서 위에서 k개의 (출처, 내용)을 돌려준다.
def search(conn, question, k=3, source=None):
    return [chunks[id] for id in hybrid_search(conn, question, source)[:k]]
