import sys

import numpy as np
from fastembed import TextEmbedding

# 1. 청크 : 문서를 문단 단위로 자른다.
with open("doc.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 임베딩 + 저장
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


# 3. 검색 : k를 주지 않으면 전체 순위를 돌려준다. (디버깅용)
def retrieve(question, k=None):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


# 4. 질문마다 전체 순위를 출력한다. k 안에 들어온 청크에 * 표시를 한다.
K = 2
questions = sys.argv[1:] or ["배송비 안 내려면?", "돈 돌려받고 싶어요", "환불하고 싶어요"]
for question in questions:
    print("질문:", question)
    for rank, (score, chunk) in enumerate(retrieve(question), 1):
        mark = "*" if rank <= K else " "
        print(f"  {mark} {rank}위 {score:.3f} {chunk}")
