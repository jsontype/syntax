import psycopg

from search import DB_URL, chunks, hybrid_search, keyword_search, vector_search

# 1. 평가셋을 읽는다. 한 줄이 "질문|정답 청크의 출처|정답 청크에 들어 있는 글"
with open("evalset.txt", encoding="utf-8") as f:
    evalset = [line.strip().split("|") for line in f if line.strip()]


# 2. 정답 청크가 검색 결과(청크 id 목록)의 몇 위에 있는지 찾는다. 결과에 없으면 None
def rank_of(ids, source, key):
    for rank, id in enumerate(ids, 1):
        if chunks[id][0] == source and key in chunks[id][1]:
            return rank
    return None


# 3. 검색 방식별로 recall@k 를 출력한다.
with psycopg.connect(DB_URL) as conn:
    results = {
        "벡터": [rank_of(vector_search(conn, question), source, key) for question, source, key in evalset],
        "키워드": [rank_of(keyword_search(question), source, key) for question, source, key in evalset],
        "hybrid": [rank_of(hybrid_search(conn, question), source, key) for question, source, key in evalset],
    }

print(f"질문 {len(evalset)}개")
for name, ranks in results.items():
    cells = []
    for k in (1, 2, 3):
        hit = sum(1 for rank in ranks if rank is not None and rank <= k)
        cells.append(f"recall@{k} {hit / len(evalset):.2f} ({hit}개)")
    print(f"  {name} : " + " / ".join(cells))

# 4. 앱이 쓰는 hybrid 가 3위 안에 못 넣은 질문을 출력한다.
print("[hybrid] 3위 안에 못 넣은 질문")
for (question, source, key), rank in zip(evalset, results["hybrid"]):
    if rank is None or rank > 3:
        print(f"  {question} → {'결과에 없음' if rank is None else f'{rank}위'}")
