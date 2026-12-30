import json
import os
import sys

import anthropic
import numpy as np
from fastembed import TextEmbedding

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
LLM = "claude-opus-5-5"

SYSTEM = """[자료]에 있는 내용만으로 답한다.
자료에 없는 것은 추측하지 말고 '자료에 없음'이라고만 답한다.
답한 문장 끝에는 근거가 된 자료 번호를 [1]처럼 적는다."""

# 1. 색인 파일을 읽는다. 임베딩은 index.py 가 미리 해 두었다.
if not os.path.exists("index.json"):
    sys.exit("index.json 이 없다. 먼저 python index.py 를 실행한다.")
with open("index.json", encoding="utf-8") as f:
    index = json.load(f)
chunks = index["chunks"]
vectors = np.array(index["vectors"])

# 2. 질문은 색인할 때와 같은 모델로 임베딩해야 한다. 그래서 모델 이름을 색인 파일에서 읽는다.
model = TextEmbedding(index["model"])


# 3. 검색
def retrieve(question, k=3):
    q = next(iter(model.embed([question])))
    scores = vectors @ q / (np.linalg.norm(vectors, axis=1) * np.linalg.norm(q))
    top = np.argsort(scores)[::-1][:k]
    return [(float(scores[i]), chunks[i]) for i in top]


# 4. 프롬프트 조립
def build_prompt(question, found):
    context = "\n".join(f"[{n}] {chunk}" for n, (score, chunk) in enumerate(found, 1))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 5. 생성
def answer(client, question, found):
    response = client.messages.create(
        model=LLM,
        max_tokens=16000,
        system=SYSTEM,
        messages=[{"role": "user", "content": build_prompt(question, found)}],
    )
    if response.stop_reason == "refusal":
        return "모델이 답변을 거절했다."
    return "".join(block.text for block in response.content if block.type == "text")


# 6. 질문을 입력받아 답과 근거를 출력한다. 빈 줄을 입력하면 끝난다.
#    키가 없으면 검색 결과(근거)만 보여 준다.
client = anthropic.Anthropic() if os.environ.get("ANTHROPIC_API_KEY") else None
if client is None:
    print("ANTHROPIC_API_KEY 가 없어서 답은 만들지 않고 근거만 보여 준다.")
while True:
    question = input("질문> ").strip()
    if not question:
        break
    found = retrieve(question)
    if client is not None:
        print("답:", answer(client, question, found))
    for n, (score, chunk) in enumerate(found, 1):
        print(f"  [{n}] {score:.3f} {chunk}")
