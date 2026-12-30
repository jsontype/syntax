import operator
import os
import sys
from typing import Annotated, TypedDict

import anthropic
from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
MODEL = "claude-opus-5-5"

# 모델에 줄 지시문. 대화 도중에 바꾸지 않는다.
SYSTEM = "너는 쇼핑몰 고객센터 상담원이다. 한두 문장으로 짧게 답한다."

# 1. API 키를 확인한다. 없으면 넣는 방법을 알려 주고 끝낸다.
if not os.environ.get("ANTHROPIC_API_KEY"):
    sys.exit(
        "ANTHROPIC_API_KEY 가 없다. 환경변수에 키를 넣고 다시 실행한다.\n"
        '  mac / linux        : export ANTHROPIC_API_KEY="발급받은 키"\n'
        '  Windows PowerShell : $env:ANTHROPIC_API_KEY="발급받은 키"'
    )

client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.


class State(TypedDict):
    messages: Annotated[list[dict], operator.add]


# 2. LLM 노드 : 지금까지의 대화 전체를 Claude에 보내고, 받은 답을 assistant 메시지로 쌓는다.
def llm(state: State):
    response = client.messages.create(
        model=MODEL,
        max_tokens=16000,
        system=SYSTEM,
        messages=state["messages"],
    )
    if response.stop_reason == "refusal":
        return {"messages": [{"role": "assistant", "content": "모델이 답변을 거절했다."}]}
    # 답의 content는 블록의 리스트다. 고치지 않고 통째로 쌓는다. 다음 턴에 그대로 다시 보내기 때문이다.
    return {"messages": [{"role": "assistant", "content": response.to_dict()["content"]}]}


# 3. 메시지에서 글자만 꺼낸다. 블록 중 type이 text인 것만 모은다.
def text_of(message):
    content = message["content"]
    if isinstance(content, str):
        return content
    return "".join(block["text"] for block in content if block["type"] == "text")


builder = StateGraph(State)
builder.add_node("llm", llm)
builder.add_edge(START, "llm")
builder.add_edge("llm", END)
graph = builder.compile(checkpointer=InMemorySaver())
config = {"configurable": {"thread_id": "chat-1"}}

# 4. 두 번 묻는다. 두 번째 질문은 첫 번째 질문을 기억하고 있어야 답할 수 있다.
for text in ["제 주문번호는 1001번이에요.", "제 주문번호가 몇 번이라고 했죠?"]:
    result = graph.invoke({"messages": [{"role": "user", "content": text}]}, config)
    print("나:", text)
    print("봇:", text_of(result["messages"][-1]))

# 5. State에 쌓인 메시지를 본다. 역할과, content에 든 블록의 종류만 출력한다.
print("[messages]")
for message in graph.get_state(config).values["messages"]:
    content = message["content"]
    kinds = "글자" if isinstance(content, str) else [block["type"] for block in content]
    print(message["role"], ":", kinds)
