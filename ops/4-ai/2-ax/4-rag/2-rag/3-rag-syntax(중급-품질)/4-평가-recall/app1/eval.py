from search import chunks, hybrid_search, keyword_search, vector_search

METHODS = [("벡터", vector_search), ("키워드", keyword_search), ("hybrid", hybrid_search)]

# 1. 평가셋을 읽는다. 한 줄이 "질문|정답 청크에 들어 있는 글"
with open("evalset.txt", encoding="utf-8") as f:
    evalset = [line.strip().split("|") for line in f if line.strip()]


# 2. 정답 청크가 검색 결과의 몇 위에 있는지 찾는다. 결과에 없으면 None
def rank_of(search, question, key):
    for rank, (score, i) in enumerate(search(question), 1):
        if key in chunks[i]:
            return rank
    return None


ranks = {name: [rank_of(search, question, key) for question, key in evalset] for name, search in METHODS}

# 3. recall@k : 정답 청크가 k위 안에 들어온 질문의 비율
print(f"질문 {len(evalset)}개")
for name, search in METHODS:
    cells = []
    for k in (1, 2, 3):
        hit = sum(1 for rank in ranks[name] if rank is not None and rank <= k)
        cells.append(f"recall@{k} {hit / len(evalset):.2f} ({hit}개)")
    print(f"  {name} : " + " / ".join(cells))

# 4. 3위 안에 못 넣은 질문을 검색 방식별로 출력한다. 고칠 곳이 여기서 보인다.
for name, search in METHODS:
    print(f"[{name}] 3위 안에 못 넣은 질문")
    for (question, key), rank in zip(evalset, ranks[name]):
        if rank is None or rank > 3:
            print(f"  {question} → {'결과에 없음' if rank is None else f'{rank}위'}")
