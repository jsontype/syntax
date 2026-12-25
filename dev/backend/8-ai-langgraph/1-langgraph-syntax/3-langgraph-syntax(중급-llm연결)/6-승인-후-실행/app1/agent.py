import json
import operator
import os
import sys
from typing import Annotated, TypedDict

import anthropic
from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END
from langgraph.types import Command, interrupt

# 생성 모델. 싸고 빠른 쪽이 필요하면 claude-haiku-5-5 로 바꾼다.
MODEL = "claude-opus-5-5"

# 모델에 줄 지시문. 대화 도중에 바꾸지 않는다.
SYSTEM = "너는 쇼핑몰 고객센터 상담원이다. 주문에 관한 것은 추측하지 말고 도구로 조회해서 답한다. 한두 문장으로 짧게 답한다."

ORDER_ID = {"type": "string", "description": "주문번호. 예: 1001"}

# 1. 도구 정의 : 조회(get_order)와 실행(refund_order). 도구 목록도 대화 도중에 바꾸지 않는다.
TOOLS = [
    {
        "name": "get_order",
        "description": "주문번호로 주문 한 건을 조회한다. 상품, 금액, 배송 상태, 구매 후 지난 날 수를 돌려준다.",
        "input_schema": {"type": "object", "properties": {"order_id": ORDER_ID}, "required": ["order_id"]},
    },
    {
        "name": "refund_order",
        "description": "주문 한 건을 환불 처리한다. 실제로 돈이 나가는 작업이다. 사용자가 환불을 분명히 요청했을 때만 쓴다.",
        "input_schema": {"type": "object", "properties": {"order_id": ORDER_ID}, "required": ["order_id"]},
    },
]

# 2. 사람의 승인을 받아야 실행하는 도구. 되돌릴 수 없는 일을 하는 도구를 여기에 적는다.
NEEDS_APPROVAL = {"refund_order"}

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


def refund_order(order_id):
    order = ORDERS.get(order_id)
    if order is None:
        return "주문을 찾을 수 없다."
    order["status"] = "환불 완료"  # 부수효과 : 실제로는 여기서 결제 취소 API를 부른다.
    return f"주문 {order_id} 을 환불 처리했다. 환불 금액 {order['price']}원"


TOOL_FUNCTIONS = {"get_order": get_order, "refund_order": refund_order}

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
    stop_reason: str
    approved: bool  # 사람이 승인했는가. approve 노드가 적고, tools 노드가 쓰고 나서 지운다.


def llm(state: State):
    response = client.messages.create(
        model=MODEL,
        max_tokens=16000,
        system=SYSTEM,
        tools=TOOLS,
        messages=state["messages"],
    )
    if response.stop_reason in ("end_turn", "tool_use") and response.content:
        content = response.to_dict()["content"]
    else:
        content = f"답을 만들지 못했다. (stop_reason: {response.stop_reason})"
    return {"messages": [{"role": "assistant", "content": content}], "stop_reason": response.stop_reason}


# 4. 승인 노드 : 실행하려는 위험한 도구를 사람에게 보여 주고 멈춘다.
#    재개하면 이 노드는 처음부터 다시 실행된다. 그래서 여기에는 부수효과를 두지 않는다.
def approve(state: State):
    calls = [
        f"{block['name']}({block['input']})"
        for block in state["messages"][-1]["content"]
        if block["type"] == "tool_use" and block["name"] in NEEDS_APPROVAL
    ]
    answer = interrupt(f"{', '.join(calls)} 을 실행할까요? (y/n)")
    return {"approved": answer == "y"}


# 5. 도구 노드 : 승인이 필요한 도구는 승인됐을 때만 실행한다.
def tools(state: State):
    results = []
    for block in state["messages"][-1]["content"]:
        if block["type"] != "tool_use":
            continue
        result = {"type": "tool_result", "tool_use_id": block["id"]}
        if block["name"] in NEEDS_APPROVAL and not state.get("approved"):
            # 거절해도 tool_result는 꼭 돌려준다. tool_use마다 짝이 되는 tool_result가 있어야 다음 요청이 통과한다.
            result["content"] = "관리자가 실행을 거절했다."
            result["is_error"] = True
        else:
            try:
                result["content"] = TOOL_FUNCTIONS[block["name"]](**block["input"])
            except Exception as error:
                result["content"] = f"도구 실행 실패: {error!r}"
                result["is_error"] = True
        print(f"  도구 : {block['name']}({block['input']}) → {result['content']}")
        results.append(result)
    # 승인은 한 번만 쓴다. 다음에 또 위험한 도구를 부르면 다시 물어봐야 한다.
    return {"messages": [{"role": "user", "content": results}], "approved": False}


# 6. 분기 : 도구 호출이 없으면 끝, 위험한 도구가 섞여 있으면 approve, 아니면 바로 tools
def route(state: State):
    if state["stop_reason"] != "tool_use":
        return END
    names = {block["name"] for block in state["messages"][-1]["content"] if block["type"] == "tool_use"}
    return "approve" if names & NEEDS_APPROVAL else "tools"


def text_of(message):
    content = message["content"]
    if isinstance(content, str):
        return content
    return "".join(block["text"] for block in content if block["type"] == "text")


builder = StateGraph(State)
builder.add_node("llm", llm)
builder.add_node("approve", approve)
builder.add_node("tools", tools)
builder.add_edge(START, "llm")
builder.add_conditional_edges("llm", route, ["approve", "tools", END])
builder.add_edge("approve", "tools")
builder.add_edge("tools", "llm")

# 7. interrupt를 쓰므로 checkpointer와 thread_id가 필요하다.
graph = builder.compile(checkpointer=InMemorySaver())
config = {"configurable": {"thread_id": "refund-1"}, "recursion_limit": 20}


# 8. 그래프를 실행한다. interrupt로 멈추면 물어본 말을 돌려주고, 끝까지 가면 None을 돌려준다.
def run(graph_input):
    for chunk in graph.stream(graph_input, config, stream_mode="updates"):
        if "__interrupt__" in chunk:
            return chunk["__interrupt__"][0].value
    return None


# 9. 질문을 받아 실행한다. 멈추면 사람에게 물어보고, 그 답으로 이어서 실행한다.
question = sys.argv[1] if len(sys.argv) > 1 else "주문 1001 환불해 주세요."
print("질문:", question)
asked = run({"messages": [{"role": "user", "content": question}]})
while asked:
    asked = run(Command(resume=input(f"  {asked} ").strip()))

print("답:", text_of(graph.get_state(config).values["messages"][-1]))
print("주문 1001 상태:", ORDERS["1001"]["status"])
