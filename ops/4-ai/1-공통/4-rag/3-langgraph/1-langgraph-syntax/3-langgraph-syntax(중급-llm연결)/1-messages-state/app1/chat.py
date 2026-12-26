import operator
from typing import Annotated, TypedDict

from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END


# 1. messages : 대화 기록. {"role": "user" 또는 "assistant", "content": 내용} 을 순서대로 쌓는다.
#    LLM API가 받는 모양 그대로다. reducer를 붙여서, 덮어쓰지 않고 뒤에 이어 붙인다.
class State(TypedDict):
    messages: Annotated[list[dict], operator.add]


# 2. LLM 자리에 넣은 가짜 봇. 마지막 질문만이 아니라 대화 전체(state["messages"])를 보고 답한다.
def bot(state: State):
    asked = [m["content"] for m in state["messages"] if m["role"] == "user"]
    text = f"{len(asked)}번째 질문 '{asked[-1]}' 을 받았습니다."
    if len(asked) > 1:
        text += f" 바로 앞 질문은 '{asked[-2]}' 였습니다."
    return {"messages": [{"role": "assistant", "content": text}]}


builder = StateGraph(State)
builder.add_node("bot", bot)
builder.add_edge(START, "bot")
builder.add_edge("bot", END)

# 3. checkpointer가 대화를 기억한다. thread_id가 대화방 번호다.
graph = builder.compile(checkpointer=InMemorySaver())
config = {"configurable": {"thread_id": "chat-1"}}

# 4. 한 턴마다 새 user 메시지 하나만 넣는다. 앞의 대화는 checkpointer가 꺼내서 붙여 준다.
for text in ["환불 되나요?", "며칠 걸려요?", "배송비는요?"]:
    result = graph.invoke({"messages": [{"role": "user", "content": text}]}, config)
    print("나:", text)
    print("봇:", result["messages"][-1]["content"])

# 5. State에 쌓인 대화 전체를 본다.
print("[messages]")
for message in graph.get_state(config).values["messages"]:
    print(message)
