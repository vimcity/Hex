#!/usr/bin/env python3
"""Generate review-only vocabulary candidates from local Org/Markdown notes."""
import argparse
import collections
import json
import math
import re
from pathlib import Path

TOKEN = re.compile(r"[A-Za-z][A-Za-z0-9]*(?:[-_][A-Za-z0-9]+)*")
SECRET = re.compile(r"(?i)(password|passwd|secret|api[_ -]?key|bearer\s|access[_ -]?token|private[_ -]?key)")
SKIP_DIRS = {".git", ".build", "node_modules", "attachments", "assets"}
STOP = set("todo done plan state notes context next implementation decisions checkpoint todos source sources user assistant tool tools true false null none nil json swift java python bash const return public private string bool int case func var let self init org markdown http https www github com users projects documents rgaur file tmp tests test testable import endif main readme agents claude".split())


def ordinary_word(word, words):
    variants = {word}
    for suffix in ("s", "es", "ed", "ing", "ly"):
        if word.endswith(suffix):
            stem = word[:-len(suffix)]
            variants.update((stem, stem + "e"))
    if word.endswith("ies"):
        variants.add(word[:-3] + "y")
    return bool(variants & words)


def mine(root, limit):
    wordlist = Path("/usr/share/dict/words")
    ordinary = set(wordlist.read_text().lower().split()) if wordlist.exists() else set()
    occurrences = collections.defaultdict(collections.Counter)
    documents = collections.defaultdict(set)
    sources = collections.defaultdict(list)
    for path in sorted(root.rglob("*")):
        if path.is_symlink() or path.suffix.lower() not in {".org", ".md"}:
            continue
        if any(part in SKIP_DIRS or part.startswith(".") for part in path.relative_to(root).parts):
            continue
        if path.stat().st_size > 2_000_000:
            continue
        text = path.read_text(encoding="utf-8")
        if "#+HEX_VOCABULARY: exclude" in text[:2_000]:
            continue
        heading = ""
        fenced = False
        for line_number, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("```"):
                fenced = not fenced
                continue
            if fenced or SECRET.search(line):
                continue
            if re.match(r"^(?:\*+|#+) ", line):
                heading = re.sub(r"^(?:\*+|#+)\s+", "", line).strip()[:120]
            clean = re.sub(r"https?://\S+|/[\w./~-]+|\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\b", " ", line)
            for match in TOKEN.finditer(clean):
                term = match.group()
                key = term.casefold()
                if not 3 <= len(term) <= 45 or key in STOP:
                    continue
                distinctive = bool(re.search(r"[a-z][A-Z]|[-_]|[A-Za-z]\d", term)) or term.isupper()
                if ordinary_word(key, ordinary) and not distinctive:
                    continue
                occurrences[key][term] += 1
                documents[key].add(str(path))
                if len(sources[key]) < 3 and not any(s["path"] == str(path) for s in sources[key]):
                    sources[key].append({"path": str(path), "line": line_number, "heading": heading})
    candidates = []
    for key, variants in occurrences.items():
        count = sum(variants.values())
        if count < 3 or len(documents[key]) < 2:
            continue
        term = variants.most_common(1)[0][0]
        score = math.log2(count + 1) * math.log2(len(documents[key]) + 1)
        candidates.append({"term": term, "count": count, "documents": len(documents[key]),
                           "score": round(score, 2), "sources": sources[key]})
    return sorted(candidates, key=lambda row: (-row["score"], row["term"]))[:limit]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.home() / "Documents/org")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--limit", type=int, default=300)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Output already exists; choose a new review file.")
    candidates = mine(args.root.expanduser().resolve(), args.limit)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    if args.output.suffix.lower() == ".org":
        lines = ["#+TITLE: Dictation vocabulary candidates — review before enabling", "#+HEX_VOCABULARY: exclude", "",
                 "Frequency is not proof that a term belongs in the glossary. No aliases or meanings are inferred.", ""]
        for row in candidates:
            lines += ["* " + row["term"], ":PROPERTIES:", ":ENABLED: no", ":ALIASES:",
                      f":COUNT: {row['count']}", f":DOCUMENTS: {row['documents']}", ":END:"]
            lines += ["[[file:" + source["path"] + "][" + Path(source["path"]).name + "]]" for source in row["sources"]]
            lines.append("")
        args.output.write_text("\n".join(lines), encoding="utf-8")
    else:
        args.output.write_text(json.dumps(candidates, indent=2) + "\n", encoding="utf-8")
    args.output.chmod(0o600)
    print(f"Wrote {len(candidates)} review-only candidates to {args.output}")


if __name__ == "__main__":
    main()
