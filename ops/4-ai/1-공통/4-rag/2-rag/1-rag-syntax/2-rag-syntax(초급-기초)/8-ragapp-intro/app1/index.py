import json

from fastembed import TextEmbedding

MODEL = "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"

# 1. 청크 : docs.txt를 문단 단위로 자른다.
with open("docs.txt", encoding="utf-8") as f:
    chunks = [c.strip() for c in f.read().split("\n\n") if c.strip()]

# 2. 임베딩 : 청크를 벡터로 바꾼다.
model = TextEmbedding(MODEL)
vectors = [vector.tolist() for vector in model.embed(chunks)]

# 3. 저장 : 모델 이름, 청크, 벡터를 파일 하나에 담는다. (색인 = 검색할 수 있게 미리 만들어 두는 작업)
with open("index.json", "w", encoding="utf-8") as f:
    json.dump({"model": MODEL, "chunks": chunks, "vectors": vectors}, f, ensure_ascii=False)

print(len(chunks), "건 색인")
