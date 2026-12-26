import json
import operator
import os
import sys
from typing import Annotated, TypedDict

import anthropic
from langgraph.graph import StateGraph, START, END

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
MODEL = "claude-opus-5-5"

# 모델에 줄 지시문. 대화 도중에 바꾸지 않는다.
SYSTEM = "너는 쇼핑몰 고객센터 상담원이다. 주문에 관한 것은 추측하지 말고 도구로 조회해서 답한다. 한두 문장으로 짧게 답한다."

# 1. 도구 정의 : 이름, 설명, 입력의 모양(JSON Schema). 모델은 설명을 읽고 언제 부를지 스스로 정한다.
TOOLS = [
    {
        "name": "get_order",
        "description": "주문번호로 주문 한 건을 조회한다. 상품, 금액, 배송 상태, 구매 후 지난 날 수를 돌려준다.",
        "input_schema": {
            "type": "object",
            "properties": {"order_id": {"type": "string", "description": "주문번호. 예: 1001"}},
            "required": ["order_id"],
        },
    }
]

# 2. 도구의 실체 : 보통의 파이썬 함수다. 실제로는 여기서 DB나 사내 API를 부른다.
ORDERS = {
    "1001": {"item": "무선 키보드", "price": 59000, "status": "배송 완료", "days_since_purchase": 3},
    "1002": {"item": "모니터 받침대", "price": 32000, "status": "배송 완료", "days_since_purchase": 12},
    "1003": {"item": "마우스 패드", "price": 9000, "status": "배송 중", "days_since_purchase": 1},
}


def get_order(order_id):
    order = ORDERS.get(order_id)
    if order is None:
        return "주문을 찾을 수 없다."
    return json.dumps(order, ensure_ascii=False)


TOOL_FUNCTIONS = {"get_order": get_order}

# 3. API 키를 확인한다. 없으면 넣는 방법을 알려 주고 끝낸다.
if not os.environ.get("ANTHROPIC_API_KEY"):
    sys.exit(
        "ANTHROPIC_API_KEY 가 없다. 환경변수에 키를 넣고 다시 실행한다.\n"
        '  mac / linux        : export ANTHROPIC_API_KEY="발급받은 키"\n'
        '  Windows PowerShell : $env:ANTHROPIC_API_KEY="발급받은 키"'
    )

client = anthropic.Anthropic()  # 환경변수 ANTHROPIC_API_KEY 를 읽는다. 코드에 키를 적지 않는다.


class State(TypedDict):
    messages: Annotated[list[dict], operator.add]
    stop_reason: str  # 모델이 멈춘 이유. 분기에서 본다.


# 4. LLM 노드 : 대화 전체와 도구 목록을 보낸다. 모델은 답을 하거나, 도구를 불러 달라고 한다.
def llm(state: State):
    response = client.messages.create(
        model=MODEL,
        max_tokens=16000,
        system=SYSTEM,
        tools=TOOLS,
        messages=state["messages"],
    )
    if response.stop_reason in ("end_turn", "tool_use") and response.content:
        # content는 블록의 리스트다. 고치지 않고 통째로 쌓는다.
        content = response.to_dict()["content"]
    else:
        # 거절(refusal), 잘림(max_tokens), 빈 답이면 content를 쌓지 않는다. tool_use 블록이 중간에 끊겨 있을 수 있다.
        content = f"답을 만들지 못했다. (stop_reason: {response.stop_reason})"
    return {"messages": [{"role": "assistant", "content": content}], "stop_reason": response.stop_reason}


# 5. 도구 노드 : 모델이 부탁한 도구(tool_use 블록)를 전부 실행하고, 결과(tool_result 블록)를 user 메시지 하나에 담는다.
def tools(state: State):
    results = []
    for block in state["messages"][-1]["content"]:
        if block["type"] != "tool_use":
            continue
        result = {"type": "tool_result", "tool_use_id": block["id"]}
        try:
            result["content"] = TOOL_FUNCTIONS[block["name"]](**block["input"])
        except Exception as error:
            # 도구가 실패해도 결과는 돌려준다. 모델이 에러를 보고 다시 시도하거나 사과할 수 있다.
            result["content"] = f"도구 실행 실패: {error!r}"
            result["is_error"] = True
        print(f"  도구 : {block['name']}({block['input']}) → {result['content']}")
        results.append(result)
    return {"messages": [{"role": "user", "content": results}]}


# 6. 분기 : 모델이 도구를 불러 달라고 했으면(tool_use) tools로, 아니면 끝낸다.
def route(state: State):
    return "tools" if state["stop_reason"] == "tool_use" else END


# 7. 메시지에서 글자만 꺼낸다.
def text_of(message):
    content = message["content"]
    if isinstance(content, str):
        return content
    return "".join(block["text"] for block in content if block["type"] == "text")


builder = StateGraph(State)
builder.add_node("llm", llm)
builder.add_node("tools", tools)
builder.add_edge(START, "llm")
builder.add_conditional_edges("llm", route, ["tools", END])

# 8. 루프 : 도구 결과를 들고 다시 모델에게 간다. 모델이 도구를 그만 부를 때까지 돈다.
builder.add_edge("tools", "llm")
graph = builder.compile()

# 9. 질문을 받아 실행한다. recursion_limit은 모델이 도구를 끝없이 부를 때를 위한 안전장치다.
question = sys.argv[1] if len(sys.argv) > 1 else "주문 1003 지금 어디쯤이에요?"
print("질문:", question)
result = graph.invoke({"messages": [{"role": "user", "content": question}]}, {"recursion_limit": 10})
print("답:", text_of(result["messages"][-1]))

# 10. 쌓인 메시지를 본다. 역할과, content에 든 블록의 종류만 출력한다.
print("[messages]")
for message in result["messages"]:
    content = message["content"]
    kinds = "글자" if isinstance(content, str) else [block["type"] for block in content]
    print(message["role"], ":", kinds)
