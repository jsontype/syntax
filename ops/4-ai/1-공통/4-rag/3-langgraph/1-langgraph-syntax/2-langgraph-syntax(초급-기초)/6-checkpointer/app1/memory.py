import operator
from typing import Annotated, TypedDict

from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import StateGraph, START, END


class State(TypedDict):
    question: str
    history: Annotated[list[str], operator.add]


# 받은 질문을 history에 쌓는다.
def remember(state: State):
    return {"history": [state["question"]]}


builder = StateGraph(State)
builder.add_node("remember", remember)
builder.add_edge(START, "remember")
builder.add_edge("remember", END)

# 1. checkpointer 없이 compile : 실행이 끝나면 State가 사라진다. 부를 때마다 처음부터다.
plain = builder.compile()
print("[checkpointer 없음]")
print(plain.invoke({"question": "환불 되나요?"})["history"])
print(plain.invoke({"question": "며칠 걸려요?"})["history"])

# 2. checkpointer를 주고 compile : 스텝이 끝날 때마다 State가 저장된다.
graph = builder.compile(checkpointer=InMemorySaver())

# 3. thread_id : 대화방 번호. 같은 번호로 부르면 저장된 State에서 이어진다.
room_a = {"configurable": {"thread_id": "room-a"}}
room_b = {"configurable": {"thread_id": "room-b"}}

print("[checkpointer 있음]")
print("a:", graph.invoke({"question": "환불 되나요?"}, room_a)["history"])
print("a:", graph.invoke({"question": "며칠 걸려요?"}, room_a)["history"])
print("b:", graph.invoke({"question": "배송비는요?"}, room_b)["history"])

# 4. get_state : 저장된 State를 꺼내 본다. next는 다음에 실행할 노드다. 비어 있으면 끝까지 갔다는 뜻이다.
snapshot = graph.get_state(room_a)
print("[get_state]")
print("values:", snapshot.values)
print("next:", snapshot.next)

# 5. get_state_history : 저장된 기록 전체. 최신 것부터 나온다.
print("[get_state_history]")
for snapshot in graph.get_state_history(room_a):
    print(snapshot.metadata["step"], snapshot.next, snapshot.values.get("history"))

# 6. checkpointer가 있는데 thread_id 없이 부르면 에러가 난다.
print("[thread_id 없음]")
try:
    graph.invoke({"question": "배송비는요?"})
except ValueError as error:
    print("ValueError:", error)
