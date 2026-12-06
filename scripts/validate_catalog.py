#!/usr/bin/env python3
"""Validate the bundled content catalog. Standard library only.

Usage: python scripts/validate_catalog.py [path/to/Content]

Exits 0 when everything is fine, 1 on any problem (one message per problem).
"""
import json
import pathlib
import sys

# 7 English categories plus the Latvian and Russian starter categories.
EXPECTED_CATEGORIES = 11
MIN_ITEMS = 30
MIN_PER_CATEGORY = 3
MIN_WORDS = 12
MAX_LINE_CHARS = 2000
REQUIRED_TEXT_FIELDS = ("id", "categoryId", "title", "author", "summary",
                        "sourceType", "license", "contentFile")
PLACEHOLDERS = ("lorem", "todo", "tbd", "placeholder")
# Paragraphs shorter than this are ignored by the duplicate check, so that
# ordinary one-line dialogue ("No.", "And here?") cannot cause a false alarm.
DUPLICATE_MIN_WORDS = 6

problems = []


def problem(message):
    problems.append(message)


def nonempty_string(value):
    return isinstance(value, str) and value.strip() != ""


def stanzas(text):
    """Blocks of consecutive non-empty lines."""
    blocks, current = [], []
    for line in text.split("\n"):
        if line.strip():
            current.append(line)
        elif current:
            blocks.append(current)
            current = []
    if current:
        blocks.append(current)
    return blocks


def validate_quizzes(quizzes_dir, bodies_by_item_id, valid_item_ids, item_versions):
    """Every <id>.quiz.json: 4 distinct answers, valid correctIndex, verbatim quote,
    complete sets of three (beginning/middle/end), matching contentVersion."""
    if not quizzes_dir.is_dir():
        return
    for qpath in sorted(quizzes_dir.glob("*.quiz.json")):
        name = qpath.name
        raw = qpath.read_bytes()
        if raw.startswith(b"\xef\xbb\xbf"):
            problem(f"{name}: starts with a UTF-8 BOM")
            raw = raw[3:]
        try:
            quiz = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            problem(f"{name}: does not parse ({exc})")
            continue
        if not isinstance(quiz, dict):
            problem(f"{name}: root must be an object")
            continue

        cid = quiz.get("catalogItemId")
        if cid not in valid_item_ids:
            problem(f"{name}: catalogItemId '{cid}' is not a catalog item")
        version = quiz.get("contentVersion")
        if cid in item_versions and version != item_versions[cid]:
            problem(f"{name}: contentVersion {version} does not match the catalog item ({item_versions[cid]})")

        body = bodies_by_item_id.get(cid)
        questions = quiz.get("questions")
        if not isinstance(questions, list) or not (3 <= len(questions) <= 9):
            problem(f"{name}: 'questions' must be a list of 3 to 9 items")
            continue

        sets = {}
        for q in questions:
            qid = q.get("id") if nonempty_string(q.get("id")) else "?"
            tag = f"{name}/{qid}"
            answers = q.get("answers")
            if not isinstance(answers, list) or len(answers) != 4:
                problem(f"{tag}: needs exactly 4 answers")
            elif len(set(answers)) != 4:
                problem(f"{tag}: answers must be distinct")
            ci = q.get("correctIndex")
            if not isinstance(ci, int) or isinstance(ci, bool) or not (0 <= ci <= 3):
                problem(f"{tag}: correctIndex must be 0-3")
            if not nonempty_string(q.get("question")):
                problem(f"{tag}: 'question' is missing or empty")
            if not nonempty_string(q.get("recap")):
                problem(f"{tag}: 'recap' is missing or empty")
            quote = q.get("quote")
            if not nonempty_string(quote):
                problem(f"{tag}: 'quote' is missing or empty")
            elif body is not None:
                norm_quote = quote.replace("\r\n", "\n").replace("\r", "\n").strip()
                if norm_quote not in body:
                    problem(f"{tag}: quote does not appear verbatim in the text: \"{quote[:50]}...\"")
            s = q.get("set")
            pos = q.get("position")
            if s not in (1, 2, 3):
                problem(f"{tag}: 'set' must be 1, 2 or 3")
            if pos not in ("beginning", "middle", "end"):
                problem(f"{tag}: 'position' must be beginning/middle/end")
            sets.setdefault(s, []).append(pos)

        for s in sorted(k for k in sets.keys() if k in (1, 2, 3)):
            if sorted(sets[s]) != ["beginning", "end", "middle"]:
                problem(f"{name}: set {s} must have one beginning, one middle and one end question")
        ordered = sorted(k for k in sets.keys() if k in (1, 2, 3))
        if ordered and ordered != list(range(1, len(ordered) + 1)):
            problem(f"{name}: sets must be numbered 1..n with no gaps, found {ordered}")


def main():
    default_root = (pathlib.Path(__file__).resolve().parent.parent
                    / "app" / "OneWordAtATime" / "Resources" / "Content")
    root = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else default_root
    catalog_path = root / "catalog.json"
    texts_dir = root / "texts"

    if not catalog_path.is_file():
        print(f"ERROR: catalog not found: {catalog_path}")
        return 1
    try:
        raw = catalog_path.read_bytes()
        if raw.startswith(b"\xef\xbb\xbf"):
            problem("catalog.json: starts with a UTF-8 BOM")
            raw = raw[3:]
        manifest = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        print(f"ERROR: catalog.json does not parse: {exc}")
        return 1
    if not isinstance(manifest, dict):
        print("ERROR: catalog.json root must be an object")
        return 1

    if not isinstance(manifest.get("version"), int):
        problem("catalog.json: 'version' must be an integer")
    categories = manifest.get("categories")
    items = manifest.get("items")
    if not isinstance(categories, list):
        problem("catalog.json: 'categories' must be a list")
        categories = []
    if not isinstance(items, list):
        problem("catalog.json: 'items' must be a list")
        items = []

    # Categories
    if len(categories) != EXPECTED_CATEGORIES:
        problem(f"expected exactly {EXPECTED_CATEGORIES} categories, found {len(categories)}")
    category_ids = []
    for index, cat in enumerate(categories):
        if not isinstance(cat, dict):
            problem(f"category #{index + 1}: must be an object")
            continue
        label = cat.get("id") or f"#{index + 1}"
        for field in ("id", "name", "blurb"):
            if not nonempty_string(cat.get(field)):
                problem(f"category {label}: '{field}' is missing or empty")
        if not isinstance(cat.get("sortOrder"), int) or isinstance(cat.get("sortOrder"), bool):
            problem(f"category {label}: 'sortOrder' must be an integer")
        if isinstance(cat.get("id"), str):
            if cat["id"] in category_ids:
                problem(f"duplicate category id: {cat['id']}")
            category_ids.append(cat["id"])

    # Items
    if len(items) < MIN_ITEMS:
        problem(f"expected at least {MIN_ITEMS} items, found {len(items)}")
    seen_ids = set()
    seen_files = set()
    per_category = {cid: 0 for cid in category_ids}
    featured_count = 0
    rows = []
    paragraphs_seen = {}
    total_words = 0
    bodies_by_item_id = {}
    item_versions = {}

    for index, item in enumerate(items):
        if not isinstance(item, dict):
            problem(f"item #{index + 1}: must be an object")
            continue
        item_id = item.get("id") if nonempty_string(item.get("id")) else f"#{index + 1}"
        for field in REQUIRED_TEXT_FIELDS:
            if not nonempty_string(item.get(field)):
                problem(f"{item_id}: '{field}' is missing or empty")
        if not nonempty_string(item.get("language")):
            problem(f"{item_id}: 'language' is missing or empty")
        if "sourceUrl" in item and item["sourceUrl"] is not None and not nonempty_string(item["sourceUrl"]):
            problem(f"{item_id}: 'sourceUrl' must be null or a non-empty string")
        for field in ("contentVersion", "sortOrder"):
            if not isinstance(item.get(field), int) or isinstance(item.get(field), bool):
                problem(f"{item_id}: '{field}' must be an integer")
        if not isinstance(item.get("featured"), bool):
            problem(f"{item_id}: 'featured' must be true or false")
        elif item["featured"]:
            featured_count += 1

        if item_id in seen_ids:
            problem(f"duplicate item id: {item_id}")
        seen_ids.add(item_id)
        if isinstance(item.get("contentVersion"), int) and not isinstance(item.get("contentVersion"), bool):
            item_versions[item_id] = item["contentVersion"]

        category_id = item.get("categoryId")
        if category_id in per_category:
            per_category[category_id] += 1
        elif nonempty_string(category_id):
            problem(f"{item_id}: categoryId '{category_id}' does not exist")

        content_file = item.get("contentFile")
        if not nonempty_string(content_file):
            continue
        if content_file in seen_files:
            problem(f"{item_id}: contentFile '{content_file}' is used by more than one item")
        seen_files.add(content_file)
        if "/" in content_file or "\\" in content_file:
            problem(f"{item_id}: contentFile must be a bare file name, got '{content_file}'")
            continue
        path = texts_dir / content_file
        if not path.is_file():
            problem(f"{item_id}: content file not found: texts/{content_file}")
            continue

        data = path.read_bytes()
        if data.startswith(b"\xef\xbb\xbf"):
            problem(f"{content_file}: starts with a UTF-8 BOM")
            data = data[3:]
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError as exc:
            problem(f"{content_file}: not valid UTF-8 ({exc})")
            continue
        if "\r" in text:
            problem(f"{content_file}: contains carriage returns (CR); use LF line endings")
        if "\t" in text:
            problem(f"{content_file}: contains a tab character")
        if "\x00" in text:
            problem(f"{content_file}: contains a NUL character")
        if not text.strip():
            problem(f"{content_file}: empty after stripping whitespace")
            continue

        lines = text.replace("\r", "").split("\n")
        for number, line in enumerate(lines, start=1):
            if len(line) > MAX_LINE_CHARS:
                problem(f"{content_file}: line {number} is {len(line)} characters (max {MAX_LINE_CHARS})")
        lowered = text.lower()
        for word in PLACEHOLDERS:
            if word in lowered:
                problem(f"{content_file}: contains placeholder text '{word}'")

        # Normalized body, matching the Swift loader (CRLF→LF, BOM already stripped, trimmed).
        bodies_by_item_id[item_id] = text.replace("\r\n", "\n").replace("\r", "\n").strip()

        words = len(text.split())
        nonempty_lines = [line for line in lines if line.strip()]
        blocks = stanzas(text.replace("\r", ""))
        total_words += words
        rows.append((item_id, words, len(nonempty_lines)))
        if words < MIN_WORDS:
            problem(f"{item_id}: only {words} words (minimum {MIN_WORDS})")

        if category_id == "sonnets" and len(nonempty_lines) != 14:
            problem(f"{item_id}: a sonnet needs exactly 14 non-empty lines, found {len(nonempty_lines)}")
        if category_id == "haikus":
            if len(nonempty_lines) != 9:
                problem(f"{item_id}: a haiku sequence needs exactly 9 non-empty lines, found {len(nonempty_lines)}")
            if len(blocks) != 3 or any(len(block) != 3 for block in blocks):
                shape = "/".join(str(len(block)) for block in blocks)
                problem(f"{item_id}: a haiku sequence needs 3 stanzas of 3 lines, found {shape}")

        for block in blocks:
            paragraph = " ".join(" ".join(block).split())
            if len(paragraph.split()) < DUPLICATE_MIN_WORDS:
                continue
            first = paragraphs_seen.setdefault(paragraph, content_file)
            if first != content_file:
                problem(f"{content_file}: shares an identical paragraph with {first}: "
                        f"\"{paragraph[:60]}...\"")

    for category_id, count in per_category.items():
        if count < MIN_PER_CATEGORY:
            problem(f"category {category_id}: only {count} items (minimum {MIN_PER_CATEGORY})")
    if featured_count < 1:
        problem("no featured item: at least one item must have featured = true")

    # Quizzes ("What was it about?") — optional per item, but any present must be well-formed.
    validate_quizzes(root / "quizzes", bodies_by_item_id, seen_ids, item_versions)

    # Report
    width = max([len(row[0]) for row in rows] + [2])
    print(f"{'id'.ljust(width)}  {'words':>6}  {'lines':>5}")
    print(f"{'-' * width}  {'-' * 6}  {'-' * 5}")
    for item_id, words, line_count in rows:
        print(f"{item_id.ljust(width)}  {words:>6}  {line_count:>5}")
    print()

    if problems:
        for message in problems:
            print(f"PROBLEM: {message}")
        print(f"FAILED: {len(problems)} problem(s)")
        return 1
    print(f"OK: {len(items)} items, {total_words} words")
    return 0


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main())
