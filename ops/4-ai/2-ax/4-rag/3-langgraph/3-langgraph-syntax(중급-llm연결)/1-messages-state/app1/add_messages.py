from typing import Annotated, TypedDict

from langgraph.graph import StateGraph, START, END
from langgraph.graph.message import add_messages


# 1. add_messages : LangGraph가 준비해 둔 대화용 reducer
class State(TypedDict):
    messages: Annotated[list, add_messages]


def bot(state: State):
    last = state["messages"][-1]
    return {"messages": [{"role": "assistant", "content": f"'{last.content}' 을 받았습니다."}]}


builder = StateGraph(State)
builder.add_node("bot", bot)
builder.add_edge(START, "bot")
builder.add_edge("bot", END)
graph = builder.compile()

result = graph.invoke({"messages": [{"role": "user", "content": "환불 되나요?"}]})

# 2. dict로 넣었는데 Message 객체로 바뀌어 있다. role 대신 type, 내용은 .content 로 읽는다.
print("[객체로 바뀐다]")
for message in result["messages"]:
    print(type(message).__name__, "|", message.type, "|", message.content)

# 3. 메시지마다 id가 붙는다. 같은 id의 메시지를 넣으면 뒤에 붙지 않고 그 자리의 메시지를 바꾼다.
print("[같은 id는 교체한다]")
first = result["messages"][0]
merged = add_messages(result["messages"], [{"role": "user", "content": "배송은 언제 와요?", "id": first.id}])
for message in merged:
    print(type(message).__name__, "|", message.type, "|", message.content)
