"""
Prepares Instagram Story images for Metricool.

Instagram's own API needs a Meta developer account, which could not be registered, so stories
go out through Metricool instead. This script only PREPARES the images: it picks in-stock books,
draws the same branded 1080x1920 story as post.py, pushes the images to stories/ in this public
repo, and writes stories/queue.json listing them with public image links. It runs on GitHub
(workflow "Prepare Instagram stories"). A Claude scheduled task then reads queue.json and hands
the links to Metricool, which publishes them as Stories.

Usage:  python ig_story.py [how_many]        (default 2)
        BOOK="tawheed" python ig_story.py    (one specific book)
        DRY_RUN=1 python ig_story.py         (draw only, push nothing)

Rotation is kept in state/ig_posted.json, separate from the Telegram rotation, and no book
repeats until every in-stock book has had a turn.
"""
import json
import os
import random
import subprocess
import sys
import time

import post

STATE = post.ROOT / "state" / "ig_posted.json"
QUEUE = post.STORY_DIR / "queue.json"
REPO = os.getenv("GITHUB_REPOSITORY", "dagestanandforget2/dar-al-athari-autopost")
KEEP = 12  # story images kept in the repo (Metricool needs the link to stay alive until it posts)
IDENT = ["-c", "user.name=dar-al-athari-tasks", "-c", "user.email=autopost-bot@users.noreply.github.com"]
SKIP_WORDS = ("damaged", "clearance")


def git(*args, check=True):
    return subprocess.run(["git", *IDENT, *args], cwd=post.ROOT, check=check)


def choose(books, state, n):
    picked = []
    for _ in range(n):
        posted = set(state["posted"]) | {b["handle"] for b in picked}
        remaining = [b for b in books if b["handle"] not in posted]
        if not remaining:  # every book has had a turn -> new cycle
            state["posted"] = []
            remaining = [b for b in books if b not in picked] or books
        picked.append(random.choice(remaining))
    return picked


def main():
    dry = os.getenv("DRY_RUN") == "1"
    wanted = os.getenv("BOOK", "").strip()
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 2
    state = json.loads(STATE.read_text()) if STATE.exists() else {"posted": [], "history": []}

    if wanted:
        scored = post.find_book(post.fetch_books(include_sold_out=True), wanted)
        if not scored or scored[0][0] < 0.75:
            sys.exit(f"No book found matching '{wanted}'.")
        if not scored[0][1]["in_stock"]:
            sys.exit(f"'{scored[0][1]['title']}' is sold out, so no story was made.")
        books = [scored[0][1]]
    else:
        pool = [b for b in post.fetch_books()
                if not any(w in b["title"].lower() for w in SKIP_WORDS)]
        if not pool:
            sys.exit("No in-stock books with photos found.")
        books = choose(pool, state, n)

    post.STORY_DIR.mkdir(exist_ok=True)
    made = []
    for i, book in enumerate(books):
        path = post.STORY_DIR / f"{book['handle'][:80]}-{int(time.time())}{i}.jpg"
        post.render_story(book, post.download_image(book["image"])).save(path, "JPEG", quality=92)
        made.append((book, path))

    if dry:
        for book, path in made:
            print(f"DRY|{path}|{book['title']}")
        return

    removed = post.prune_old_stories(keep=KEEP)
    for book, _ in made:
        if book["handle"] not in state["posted"]:
            state["posted"].append(book["handle"])
        state["history"] = (state.get("history", []) + [
            {"handle": book["handle"], "time": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime())}])[-200:]
    STATE.write_text(json.dumps(state, indent=2, ensure_ascii=False) + "\n")

    from datetime import datetime
    from zoneinfo import ZoneInfo
    now = datetime.now(ZoneInfo("America/New_York"))
    QUEUE.write_text(json.dumps({
        "date": now.strftime("%Y-%m-%d"),
        "made_at": now.strftime("%Y-%m-%d %H:%M %Z"),
        "stories": [{
            "image": f"https://raw.githubusercontent.com/{REPO}/main/stories/{path.name}",
            "title": book["title"], "price": post.fmt_price(book["price"]),
            "handle": book["handle"], "url": book["url"]} for book, path in made],
    }, indent=2, ensure_ascii=False) + "\n")

    git("add", "-A", str(post.STORY_DIR), str(STATE))
    git("commit", "-q", "-m", "ig story: " + ", ".join(b["handle"][:40] for b, _ in made) + " [skip ci]")
    for attempt in range(4):
        if git("push", "-q", "origin", "HEAD:main", check=False).returncode == 0:
            break
        git("pull", "-q", "--rebase", "origin", "main", check=False)
        time.sleep(3)
    else:
        sys.exit("Could not push the story images.")

    for book, path in made:
        url = f"https://raw.githubusercontent.com/{REPO}/main/stories/{path.name}"
        print(f"STORY|{url}|{book['title']}|{post.fmt_price(book['price'])}|{book['url']}")


if __name__ == "__main__":
    main()
