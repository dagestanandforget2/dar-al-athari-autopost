# Dar Al Athari Autopost

Posts in-stock books from daralathari.com every day:
- **Telegram channel**: two books a day (12:20 PM and 7:15 PM New York time), each with photo, title, price and a "Buy now" button
- **Instagram Story**: three books a day, as a branded image with title, price and site (published through Metricool):
  the same two books as Telegram, plus one more at about 4:30 PM that goes to Instagram only

Books rotate randomly and none repeats until every book has been posted.
Sold-out books are skipped automatically. New books are picked up automatically.

**Run it now:** Actions → Post a book → Run workflow.
**Change times:** edit the `cron` lines in `.github/workflows/autopost.yml` (times are UTC).

**Post a specific book:** Actions → Post a book → Run workflow → type part of the title in "Book name"
(e.g. `tawheed`, `three fundamental principles`, `ثلاثة الأصول`). Works from the GitHub phone app too.

**Post by messaging the bot:** DM your Telegram bot a book name (English or Arabic, one per line for several),
or `/random`. It replies ⏳ instantly and ✅ about a minute later when posted. Only the ID in `TELEGRAM_OWNER_ID` can use it.
Messages reach GitHub through the Cloudflare Worker in `cloudflare/worker.js`.

**Flash sales (Telegram bot):** `/sale kitab tawheed 20% 24h` or `/sale kitab tawheed $12 6h` (default 24h),
`/sales` to list, `/endsale kitab tawheed` to end early. Lowers the price on the store (old price crossed out),
announces it, and a job every 10 minutes restores the price when time is up.
Needs secrets `SHOPIFY_CLIENT_ID` and `SHOPIFY_CLIENT_SECRET` (Shopify Dev Dashboard app with product read/write access).

**Sale roundups:** when 2+ in-stock books are on sale (not counting anything in a Damaged or Clearance collection, or with those words in the title) (flash sales or a compare-at price set in Shopify),
one scheduled post a day becomes a roundup featuring 2–3 sale books (rotating), as a Telegram album and one IG story.
`/salepost` posts one now. `/sale` with one book per line starts them all and announces them in one roundup.
Change the frequency with `ROUNDUP_EVERY_HOURS` (default 20).

**Discount codes (Telegram bot):** `/code RAMADAN15 15%` creates a 15%-off-everything code (48h default) in Shopify
and announces it; `/code TAWHEED5 $5 kitab at-tauhid 3d` for one book; `/code Sharh` announces an existing code;
`/codes` lists active codes with uses and sales; `/endcode CODE` switches one off. Posts link to
daralathari.com/discount/CODE so the code applies automatically. Needs `read_discounts` + `write_discounts` on the Shopify app.

**New arrivals (Telegram bot):** `/newbooks` announces every in-stock book published in the last 24 hours
(`/newbooks 3d` to look further back) in ONE post: a short blurb, an album of up to 10 covers, each title with price
and link, plus an IG story with up to 4 covers. Already-announced books and Damaged/Clearance copies are skipped.

**Blog guides (Instagram Story + Telegram):** shares a *published* Book Guides article: title, summary and image
are read from the live page. Three ways to start it:
- the blog-writing scheduled task adds a file to `blog-queue/` after you approve a post (automatic);
- Actions → Share a blog article → Run workflow → paste the article link or handle;
- DM the bot `/blog <link or handle>` (add ` again` at the end to re-share).
Each article is shared once (`state/blog_posted.json`).

**Alerts from the scheduled tasks (Telegram DMs):** the Claude scheduled tasks message you through the bot when
they need your input (e.g. a blog draft waiting for approval) or when something didn't run normally. A task runs
`./notify.sh "message"`, which pushes a file to `notify/`; the "Telegram alerts" workflow sends it to
`TELEGRAM_OWNER_ID` and moves it to `notify/sent/`. A daily watchdog task also checks that every scheduled task ran.

**Tracking:** every store link posted to Telegram carries `utm_source=telegram` and a campaign name
(`autopost`, `newbooks`, `sale`, `blog`, `code`), so Shopify's reports show the visits and orders the channel sends.

**Instagram Stories (through Metricool):** Instagram's own API needs a Meta developer account, so stories go out
through Metricool instead. Everything that posts to Telegram (the two daily books, sale roundups, bot posts, flash sales,
new arrivals, discount codes, blog shares) also draws a story image and drops a small file in `ig-pending/`.
A Claude scheduled task ("Dar Al Athari – Instagram Stories") runs just after each daily post (12:29 PM and 7:29 PM
New York time, plus 4:29 PM for the third book, below), hands the waiting images to Metricool, and deletes the files. So Instagram always shows the same
book as Telegram, a few minutes later; anything posted from the bot between those times goes out at the next run.

**Third Instagram book of the day:** the same scheduled task also runs at 4:29 PM. On that run it first runs
`./ig-extra.sh`, which writes today's date into `ig-request/request.txt`. That push starts "Post a book" in
Instagram-only mode: it picks the next book in the same rotation (so nothing repeats), draws the story and queues it
in `ig-pending/`, and the task hands it to Metricool a couple of minutes later. Nothing is sent to Telegram.
To go back to two a day, remove the 4:29 PM run from the scheduled task.

**Fonts:** the Amiri fonts live in `fonts/` in this repo, so posting never depends on a download.

**If a scheduled post fails:** the workflow DMs you on Telegram straight away.
