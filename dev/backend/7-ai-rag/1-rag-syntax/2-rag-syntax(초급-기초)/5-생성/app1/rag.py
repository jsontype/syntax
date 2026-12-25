import os
import sys

import anthropic
import numpy as np
from fastembed import TextEmbedding

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
LLM = "claude-opus-5-5"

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


# 5. 생성 : 조립한 프롬프트를 LLM에 보내고 답을 받는다.
def answer(question):
    client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.
    response = client.messages.create(
        model=LLM,
        max_tokens=16000,
        system=SYSTEM,
        messages=[{"role": "user", "content": build_prompt(question)}],
    )
    if response.stop_reason == "refusal":
        return "모델이 답변을 거절했다."
    return "".join(block.text for block in response.content if block.type == "text")


# 6. 질문을 받아 답을 출력한다. 키가 없으면 LLM에 보낼 내용까지만 보여 준다.
question = sys.argv[1] if len(sys.argv) > 1 else "물건 받고 나서 돈 돌려받을 수 있나요?"
print("질문:", question)
if os.environ.get("ANTHROPIC_API_KEY"):
    print("답:", answer(question))
else:
    print("답: (ANTHROPIC_API_KEY 가 없어서 생성은 건너뛴다. 아래가 LLM에 보낼 내용이다)")
    print(build_prompt(question))
