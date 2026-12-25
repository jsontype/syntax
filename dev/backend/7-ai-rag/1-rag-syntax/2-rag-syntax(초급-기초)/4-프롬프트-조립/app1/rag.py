import sys

import numpy as np
from fastembed import TextEmbedding

# 생성 모델에 줄 지시문. 답하는 규칙을 적는다.
SYSTEM = "[자료]에 있는 내용만으로 답한다. 자료에 없으면 '자료에 없음'이라고 답한다."

# 1. 청크 : 문서를 문단 단위로 자른다.
with open("doc.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 임베딩 + 저장 : 청크를 벡터로 바꾼다. numpy 배열이 벡터DB 역할을 한다.
model = TextEmbedding("sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
vectors = np.array(list(model.embed(chunks)))


# 3. 검색 : 질문도 같은 모델로 임베딩해서, 코사인 유사도가 높은 순으로 k개를 고른다.
def retrieve(question, k=2):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


# 4. 프롬프트 조립 : 찾은 청크는 [자료]로, 질문은 [질문]으로 구분해서 붙인다.
def build_prompt(question):
    context = "\n---\n".join(chunk for score, chunk in retrieve(question))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 5. LLM에 보낼 내용을 출력해 본다. (아직 보내지는 않는다)
question = sys.argv[1] if len(sys.argv) > 1 else "물건 받고 나서 돈 돌려받을 수 있나요?"
print("system :", SYSTEM)
print("user   :")
print(build_prompt(question))
