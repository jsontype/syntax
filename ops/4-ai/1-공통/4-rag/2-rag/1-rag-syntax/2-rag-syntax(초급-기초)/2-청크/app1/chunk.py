# 1. 문서를 읽는다.
with open("doc.txt", encoding="utf-8") as f:
    doc = f.read()

# 2. 빈 줄을 기준으로 문단 단위로 자른다.
chunks = [c.strip() for c in doc.split("\n\n") if c.strip()]

# 3. 청크를 본다. (번호, 글자 수, 내용)
for i, chunk in enumerate(chunks):
    print(i, len(chunk), chunk)
