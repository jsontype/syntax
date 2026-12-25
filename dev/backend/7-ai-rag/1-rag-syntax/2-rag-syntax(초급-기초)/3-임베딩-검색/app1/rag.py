import sys

import numpy as np
from fastembed import TextEmbedding

# 1. 청크 : 문서를 문단 단위로 자른다. (앞 단계)
with open("doc.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 임베딩 + 저장 : 청크를 벡터로 바꾼다. 여기서는 numpy 배열이 벡터DB 역할을 한다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


# 3. 검색 : 질문도 같은 모델로 임베딩해서, 코사인 유사도가 높은 순으로 k개를 고른다.
def retrieve(question, k=2):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


# 4. 질문을 받아 검색 결과를 출력한다.
question = sys.argv[1] if len(sys.argv) > 1 else "물건 받고 나서 돈 돌려받을 수 있나요?"
print("질문:", question)
for score, chunk in retrieve(question):
    print(round(score, 3), chunk)
