import os
import sys

import anthropic
import numpy as np
from fastembed import TextEmbedding

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
LLM = "claude-opus-5-5"

# 생성 모델에 줄 지시문. 자료 밖의 말을 못 하게 하고, 근거 번호를 적게 한다.
SYSTEM = """[자료]에 있는 내용만으로 답한다.
자료에 없는 것은 추측하지 말고 '자료에 없음'이라고만 답한다.
답한 문장 끝에는 근거가 된 자료 번호를 [1]처럼 적는다."""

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


# 4. 프롬프트 조립 : 자료마다 [1], [2] 번호를 붙인다. 답에서 이 번호로 근거를 가리킨다.
def build_prompt(question, found):
    context = "\n".join(f"[{n}] {chunk}" for n, (score, chunk) in enumerate(found, 1))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 5. 생성 : 조립한 프롬프트를 LLM에 보내고 답을 받는다.
def answer(question, found):
    client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.
    response = client.messages.create(
        model=LLM,
        max_tokens=16000,
        system=SYSTEM,
        messages=[{"role": "user", "content": build_prompt(question, found)}],
    )
    if response.stop_reason == "refusal":
        return "모델이 답변을 거절했다."
    return "".join(block.text for block in response.content if block.type == "text")


# 6. 질문을 받아 답과 근거를 같이 출력한다. 검색은 한 번만 하고 그 결과를 답과 근거에 같이 쓴다.
question = sys.argv[1] if len(sys.argv) > 1 else "물건 받고 나서 돈 돌려받을 수 있나요?"
found = retrieve(question)
print("질문:", question)
if os.environ.get("ANTHROPIC_API_KEY"):
    print("답:", answer(question, found))
else:
    print("답: (ANTHROPIC_API_KEY 가 없어서 생성은 건너뛴다)")
print("근거:")
for n, (score, chunk) in enumerate(found, 1):
    print(f"  [{n}] {score:.3f} {chunk}")
