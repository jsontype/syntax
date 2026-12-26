import sys

import numpy as np
from fastembed import TextEmbedding

# 1. 청크 : 빈 줄로 나눈 문단 하나가 청크 하나다.
with open("docs.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 임베딩 + 저장
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


# 3. 검색 : 유사도가 높은 순으로 k개를 고르고, 그중 유사도가 min_score 보다 낮은 것은 버린다.
def retrieve(question, k=3, min_score=0.0):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top if scores[i] >= min_score]


# 4. 질문, k, 유사도 기준을 받아서 검색 결과를 출력한다.
question = sys.argv[1] if len(sys.argv) > 1 else "할부 되나요?"
k = int(sys.argv[2]) if len(sys.argv) > 2 else 3
min_score = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0

found = retrieve(question, k, min_score)
print(f"질문: {question} (k={k}, 기준={min_score})")
for n, (score, chunk) in enumerate(found, 1):
    print(f"  [{n}] {score:.3f} {chunk}")
if not found:
    print("  관련 자료 없음")
