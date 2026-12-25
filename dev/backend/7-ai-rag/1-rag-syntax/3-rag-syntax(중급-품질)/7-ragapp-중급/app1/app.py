import os

import anthropic
import psycopg

from search import DB_URL, search

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
LLM = "claude-opus-5-5"

SYSTEM = """[자료]에 있는 내용만으로 답한다.
자료마다 번호와 (출처)가 붙어 있다. 출처는 그 자료가 어느 문서에서 왔는지를 뜻한다.
질문이 특정 제품을 묻는데 그 제품의 자료가 없으면, 다른 제품의 자료로 답하지 않는다.
자료에 없는 것은 추측하지 말고 '자료에 없음'이라고만 답한다.
답한 문장 끝에는 근거가 된 자료 번호를 [1]처럼 적는다."""


# 1. 프롬프트 조립 : 자료마다 번호와 출처를 붙인다.
def build_prompt(question, found):
    context = "\n".join(f"[{n}] ({source}) {content}" for n, (source, content) in enumerate(found, 1))
    return f"[자료]\n{context}\n\n[질문]\n{question}"


# 2. 생성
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


# 3. 질문을 입력받아 답과 근거를 출력한다. 빈 줄을 입력하면 끝난다.
#    "ax-300: 보증 기간이 얼마예요?" 처럼 문서 이름을 앞에 붙이면 그 문서 안에서만 찾는다.
client = anthropic.Anthropic() if os.environ.get("ANTHROPIC_API_KEY") else None
if client is None:
    print("ANTHROPIC_API_KEY 가 없어서 답은 만들지 않고 근거만 보여 준다.")
with psycopg.connect(DB_URL) as conn:
    sources = [source for (source,) in conn.execute("SELECT DISTINCT source FROM chunks ORDER BY source").fetchall()]
    print("문서:", ", ".join(sources))
    while True:
        question = input("질문> ").strip()
        if not question:
            break
        source = None
        head, colon, rest = question.partition(":")
        if colon and head.strip() in sources:
            source, question = head.strip(), rest.strip()
        found = search(conn, question, source=source)
        if client is not None:
            print("답:", answer(client, question, found))
        for n, (src, content) in enumerate(found, 1):
            print(f"  [{n}] ({src}) {content}")
