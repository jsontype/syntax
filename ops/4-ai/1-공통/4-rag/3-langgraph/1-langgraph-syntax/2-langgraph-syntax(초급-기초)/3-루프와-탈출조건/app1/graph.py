import sys
from typing import TypedDict

from langgraph.graph import StateGraph, START, END

# 검색할 문서. 질문에 키워드가 들어 있어야 찾는다. (글자 검색으로 흉내만 낸다)
DOCS = {
    "환불": "환불은 구매 후 7일 이내에만 가능하다.",
    "배송": "배송은 결제 후 2~3일이 걸린다.",
}

# 질문을 고칠 때 쓰는 말 바꾸기 표. 실제로는 이 자리에 LLM이 들어간다. (중급에서 한다)
SYNONYMS = {"돈 돌려": "환불", "언제 와": "배송 언제 와"}

# 다시 검색하는 횟수의 상한. 이 값이 탈출 조건이다.
MAX_RETRY = 2


class State(TypedDict):
    question: str
    docs: list[str]
    retry: int
    answer: str


# 1. 검색 : 질문에 키워드가 들어 있는 문서를 찾는다.
def retrieve(state: State):
    docs = [text for keyword, text in DOCS.items() if keyword in state["question"]]
    print(f"  retrieve : '{state['question']}' → {len(docs)}건")
    return {"docs": docs}


# 2. 질문 고치기 : 질문을 고치고, 고친 횟수를 센다.
def rewrite(state: State):
    question = state["question"]
    for phrase, keyword in SYNONYMS.items():
        question = question.replace(phrase, keyword)
    print(f"  rewrite  : '{state['question']}' → '{question}' (retry {state['retry'] + 1})")
    return {"question": question, "retry": state["retry"] + 1}


def generate(state: State):
    return {"answer": "근거: " + state["docs"][0]}


def give_up(state: State):
    return {"answer": "관련 문서를 찾지 못했습니다. 상담원에게 연결합니다."}


# 3. 분기 : 찾았으면 generate, 못 찾았으면 rewrite. 단, MAX_RETRY번을 고쳤으면 포기한다.
def route(state: State):
    if state["docs"]:
        return "generate"
    if state["retry"] >= MAX_RETRY:
        return "give_up"
    return "rewrite"


builder = StateGraph(State)
builder.add_node("retrieve", retrieve)
builder.add_node("rewrite", rewrite)
builder.add_node("generate", generate)
builder.add_node("give_up", give_up)
builder.add_edge(START, "retrieve")
builder.add_conditional_edges("retrieve", route, ["generate", "rewrite", "give_up"])

# 4. 루프 : rewrite가 끝나면 retrieve로 되돌아간다. 이 화살표 하나가 반복을 만든다.
builder.add_edge("rewrite", "retrieve")

builder.add_edge("generate", END)
builder.add_edge("give_up", END)
graph = builder.compile()

# 5. 질문을 받아 실행한다. recursion_limit은 탈출 조건이 고장 났을 때를 위한 마지막 안전장치다.
question = sys.argv[1] if len(sys.argv) > 1 else "돈 돌려받고 싶어요"
print("질문:", question)
result = graph.invoke({"question": question, "retry": 0}, {"recursion_limit": 20})
print("답:", result["answer"])
