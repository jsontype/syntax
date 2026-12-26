import math
import sys
from collections import Counter

import numpy as np
from fastembed import TextEmbedding

# 1. 청크 : 빈 줄로 나눈 문단 하나가 청크 하나다.
with open("docs.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 벡터 검색 준비 : 청크를 임베딩해 둔다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


# 3. 키워드 검색 준비 : 글을 두 글자씩 잘라서 토큰으로 쓴다. ("환불은" → "환불", "불은")
#    형태소 분석기가 없어도 "환불은"과 "환불하고"가 "환불"에서 만난다.
def tokenize(text):
    tokens = []
    for word in text.lower().split():
        word = "".join(ch for ch in word if ch.isalnum())
        tokens += [word[i : i + 2] for i in range(len(word) - 1)] or [word]
    return [token for token in tokens if token]


chunk_tokens = [tokenize(chunk) for chunk in chunks]
df = Counter(token for tokens in chunk_tokens for token in set(tokens))  # 그 토큰이 나오는 청크 수
avg_len = sum(len(tokens) for tokens in chunk_tokens) / len(chunks)


# 4. 벡터 검색 : (점수, 청크 번호)를 점수가 높은 순으로 돌려준다.
def vector_search(question):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    return sorted(((float(score), i) for i, score in enumerate(scores)), reverse=True)


# 5. 키워드 검색(BM25) : 질문의 토큰이 청크에 있으면 점수를 준다. 드문 토큰일수록 점수가 크다.
#    겹치는 토큰이 하나도 없는 청크는 결과에 넣지 않는다.
def keyword_search(question, k1=1.5, b=0.75):
    results = []
    for i, tokens in enumerate(chunk_tokens):
        tf = Counter(tokens)
        score = 0.0
        for token in set(tokenize(question)):
            if token in tf:
                idf = math.log(1 + (len(chunks) - df[token] + 0.5) / (df[token] + 0.5))
                score += idf * tf[token] * (k1 + 1) / (tf[token] + k1 * (1 - b + b * len(tokens) / avg_len))
        if score > 0:
            results.append((score, i))
    return sorted(results, reverse=True)


# 6. hybrid(RRF) : 두 검색의 점수가 아니라 "순위"를 합친다. 청크마다 1/(60+순위)를 더한다.
def hybrid_search(question, c=60):
    scores = Counter()
    for results in (vector_search(question), keyword_search(question)):
        for rank, (score, i) in enumerate(results, 1):
            scores[i] += 1 / (c + rank)
    return sorted(((score, i) for i, score in scores.items()), reverse=True)


# 7. 세 가지 검색 결과를 3위까지 출력한다.
question = sys.argv[1] if len(sys.argv) > 1 else "할부 되나요?"
print("질문:", question)
for name, search in [("벡터", vector_search), ("키워드", keyword_search), ("hybrid", hybrid_search)]:
    print(name)
    results = search(question)[:3]
    for rank, (score, i) in enumerate(results, 1):
        print(f"  {rank}위 {score:.4f} {chunks[i]}")
    if not results:
        print("  (겹치는 글자가 없다)")
