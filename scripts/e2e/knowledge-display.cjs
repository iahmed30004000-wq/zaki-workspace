/**
 * Real-browser check of the product displays (Q1.4): the three places, every mode, the cover-flow's swipe, the full-screen viewer, the select mode, the
 * review tools that live only in «تعديل», and the order of the sheet. It is a developer tool, NOT part of CI (CI has no browser; the same rules are pinned there
 * by tests/knowledge-display.test.ts and tests/db/knowledge-cover.test.ts).
 *
 *   node scripts/e2e/knowledge-display.cjs --seed      make six SYNTHETIC sheets (drawn shapes, no customer data) through the app's own doors, as the owner
 *   node scripts/e2e/knowledge-display.cjs [d|m] [day|night] [shots]
 *
 * Environment: E2E_BASE (the running app, default http://localhost:3000), E2E_STATE (a Playwright storage state of a signed-in OWNER), E2E_OUT (where the
 * screenshots go), E2E_IDS (the seeded sheet ids, written by --seed). Needs `playwright` and `sharp` resolvable (NODE_PATH).
 */
const { chromium } = require("playwright");
const sharp = require("sharp");
const fs = require("node:fs");
const BASE = process.env.E2E_BASE || "http://localhost:3000";
const STATE = process.env.E2E_STATE || "owner-state.json";
const OUT = process.env.E2E_OUT || "e2e-out";
const IDS_FILE = process.env.E2E_IDS || "e2e-ids.json";
const args = process.argv.slice(2);
const KIND = args.find((a) => a === "d" || a === "m") || "d";
const THEME = args.find((a) => a === "day" || a === "night") || "day";
const SHOTS = args.includes("shots");
fs.mkdirSync(OUT, { recursive: true });
const fails = [];
const ok = (c, m) => { console.log((c ? "  ok  " : "  FAIL ") + m); if (!c) fails.push(m); };
const H = { origin: BASE, "content-type": "application/json" };

const PRODUCTS = [
  ["حراك", "العناية بالبشرة والجسم", "زيت مساج دافي بالكركم والزنجبيل", ["#d97706", "#fde68a"]],
  ["زيت الأرغان", "العناية بالشعر", "ترطيب وتغذية للشعر الجاف", ["#15803d", "#bbf7d0"]],
  ["كريم الكركم", "العناية بالبشرة والجسم", "كريم يومي لنضارة البشرة", ["#b45309", "#fed7aa"]],
  ["مشدّ الظهر", "الصحة والعلاجات", "دعم مريح لأسفل الظهر", ["#1d4ed8", "#bfdbfe"]],
  ["سيروم الشعر", "العناية بالشعر", "سيروم خفيف للتقوية", ["#7e22ce", "#e9d5ff"]],
  ["شاي الأعشاب", "صحة وأعشاب", "خلطة أعشاب دافئة للمساء", ["#0f766e", "#99f6e4"]],
];

const photo = (i, k, [dark, light]) =>
  sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="900" height="1000"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${light}"/><stop offset="1" stop-color="${dark}"/></linearGradient></defs><rect width="900" height="1000" fill="url(#g)"/><circle cx="${300 + k * 70}" cy="${420 + (k % 2) * 80}" r="${150 + k * 12}" fill="#ffffff" fill-opacity="0.55"/><rect x="${380 - k * 20}" y="560" width="${220 + k * 30}" height="${300 - k * 25}" rx="40" fill="${dark}" fill-opacity="0.8"/><circle cx="700" cy="${180 + k * 40}" r="${50 + i * 6}" fill="#ffffff" fill-opacity="0.35"/></svg>`)).jpeg({ quality: 82 }).toBuffer();

const shot = (k) => {
  const bubbles = [];
  let y = 90;
  const n = 5 + (k % 3);
  for (let j = 0; j < n; j++) {
    const mine = (j + k) % 2 === 0;
    const w = 220 + ((j * 53 + k * 31) % 220);
    const h = 70 + ((j * 29 + k * 17) % 90);
    bubbles.push(`<rect x="${mine ? 420 - w : 60}" y="${y}" width="${w}" height="${h}" rx="26" fill="${mine ? "#25d366" : "#ffffff"}"/><rect x="${(mine ? 420 - w : 60) + 24}" y="${y + 22}" width="${w - 80}" height="12" rx="6" fill="#000000" fill-opacity="0.25"/><rect x="${(mine ? 420 - w : 60) + 24}" y="${y + 44}" width="${(w - 80) * 0.6}" height="12" rx="6" fill="#000000" fill-opacity="0.2"/>`);
    y += h + 26;
  }
  const height = y + 60;
  return sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="480" height="${height}"><rect width="480" height="${height}" fill="#ece5dd"/><rect width="480" height="64" fill="#075e54"/>${bubbles.join("")}</svg>`)).jpeg({ quality: 82 }).toBuffer();
};

async function seed() {
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ storageState: STATE, extraHTTPHeaders: { origin: BASE } });
  const api = ctx.request;
  const j = async (r) => { const t = await r.text(); if (!r.ok()) throw new Error(r.status() + " " + t.slice(0, 300)); return t ? JSON.parse(t) : null; };
  const upload = async (id, role, buf, extra = {}) => j(await api.post(`${BASE}/api/knowledge/${id}/media`, { multipart: { role, ...extra, file: { name: "p.jpg", mimeType: "image/jpeg", buffer: buf } } }));
  const ids = [];
  for (const [pi, [name, category, tagline, colors]] of PRODUCTS.entries()) {
    const made = await j(await api.post(`${BASE}/api/knowledge`, { headers: H, data: { title: name, category } }));
    const id = made.sheet.id;
    ids.push(id);
    await j(await api.patch(`${BASE}/api/knowledge/${id}`, { headers: H, data: { version: 1, data: { tagline, badges: pi === 0 ? ["new"] : [], sections: [{ key: "benefits", title: "لشو بينفع", kind: "chips", items: ["ترطيب", "تدفئة", "راحة"] }, { key: "usage", title: "طريقة الاستعمال", kind: "steps", items: ["نظّفي المنطقة", "دلّكي بلطف", "اتركيه بدون شطف"] }, { key: "how", title: "كيف بيشتغل", kind: "text", text: "تركيبة طبيعية بتسخن وبترطب." }], faq: [{ q: "هل بيحرق؟", a: "لا، دافي بس." }, { q: "كم مرة باليوم؟", a: "مرتين." }] } } }));
    const nPhotos = pi === 5 ? 1 : 4 + (pi % 2);
    for (let k = 0; k < nPhotos; k++) await upload(id, "GALLERY", await photo(pi, k, colors));
    if (pi === 0) {
      for (let k = 0; k < 7; k++) {
        const it = (await upload(id, "FEEDBACK", await shot(k), { covered: "1", consent: "1" })).item;
        if (k < 6) await j(await api.patch(`${BASE}/api/knowledge/${id}/media/${it.id}`, { headers: H, data: { approve: true } }));
      }
    }
    const cur = await j(await api.get(`${BASE}/api/knowledge/${id}`));
    await j(await api.put(`${BASE}/api/knowledge/${id}/status`, { headers: H, data: { status: "APPROVED", version: (cur.sheet ?? cur).version } }));
    console.log("sheet", name, id);
  }
  await browser.close();
  return ids;
}

async function verify(ids) {
  const browser = await chromium.launch();
  const phone = KIND === "m";
  const ctx = await browser.newContext({ viewport: phone ? { width: 390, height: 844 } : { width: 1366, height: 800 }, deviceScaleFactor: phone ? 2 : 1, isMobile: phone, hasTouch: phone, locale: "ar", storageState: STATE });
  await ctx.addCookies([{ name: "zaki_theme", value: THEME, domain: "localhost", path: "/" }]);
  const page = await ctx.newPage();
  const errors = [];
  page.on("console", (m) => { if (m.type() === "error") errors.push(m.text()); });
  page.on("pageerror", (e) => errors.push("pageerror " + e.message));
  const shot = async (name) => { if (SHOTS) await page.screenshot({ path: `${OUT}/${KIND}-${THEME}-${name}.png` }); };
  const mode = async (label) => { await page.getByRole("radio", { name: label }).click(); await page.waitForTimeout(700); };

  console.log("== /knowledge");
  await page.goto(`${BASE}/knowledge`, { waitUntil: "networkidle" });
  await page.waitForTimeout(1200);
  ok(await page.locator("[data-cover-flow]").count() === 1, "the cover-flow is the default");
  ok(await page.getByRole("radio", { name: "دوّار" }).getAttribute("aria-checked") === "true", "the switcher marks دوّار");
  await shot("products-flow");

  // swipe the flow with the pointer: drag toward the start side (right in Arabic) brings the next card
  const stage = page.locator("[data-cf-stage]");
  const box = await stage.boundingBox();
  const activeIndex = () => page.evaluate(() => { const els = [...document.querySelectorAll("[data-cf-i]")]; return els.findIndex((e) => e.dataset.active === "true"); });
  const before = await activeIndex();
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
  await page.mouse.down();
  const samples = [];
  for (let i = 1; i <= 8; i++) { await page.mouse.move(box.x + box.width / 2 + i * 22, box.y + box.height / 2, { steps: 1 }); await page.waitForTimeout(16); samples.push(await page.evaluate(() => document.querySelector('[data-cf-i="1"]').style.transform)); }
  await page.mouse.up();
  const after = [];
  for (let i = 0; i < 12; i++) { await page.waitForTimeout(40); after.push(await page.evaluate(() => document.querySelector('[data-cf-i="1"]').style.transform)); }
  ok(new Set(samples).size >= 6, "the cards move continuously under the finger (" + new Set(samples).size + " distinct poses)");
  ok(new Set(after).size >= 4, "after the release it keeps moving and settles (spring) — " + new Set(after).size + " poses");
  const afterIdx = await activeIndex();
  ok(afterIdx === before + 1 || afterIdx === before + 2, `swiping toward the right brought the next card (${before} → ${afterIdx})`);
  await page.waitForTimeout(500);
  await shot("products-flow-swiped");
  // keyboard: the left arrow brings the next card in Arabic
  await page.locator("[data-cover-flow]").focus();
  const k0 = await activeIndex();
  await page.keyboard.press("ArrowLeft");
  await page.waitForTimeout(600);
  ok((await activeIndex()) === k0 + 1, "the left arrow key = the next card in Arabic");
  await page.keyboard.press("ArrowRight");
  await page.waitForTimeout(600);
  ok((await activeIndex()) === k0, "the right arrow key = the previous card");

  if (phone) {
    // a REAL touch swipe (the browser's own touch events, not a mouse)
    const cdp = await ctx.newCDPSession(page);
    const touch = async (type, x, y) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: type === "touchEnd" ? [] : [{ x, y }] });
    const b = await stage.boundingBox();
    const t0 = await activeIndex();
    const y = b.y + b.height / 2;
    await touch("touchStart", b.x + b.width / 2, y);
    for (let i = 1; i <= 10; i++) { await touch("touchMove", b.x + b.width / 2 + i * 16, y); await page.waitForTimeout(12); }
    await touch("touchEnd");
    await page.waitForTimeout(900);
    ok((await activeIndex()) > t0, `a real touch swipe moves the cover-flow (${t0} → ${await activeIndex()})`);
    // a vertical touch pan is the page's: the flow does not move
    const t1 = await activeIndex();
    await touch("touchStart", b.x + b.width / 2, y);
    for (let i = 1; i <= 8; i++) { await touch("touchMove", b.x + b.width / 2 + 2, y - i * 14); await page.waitForTimeout(12); }
    await touch("touchEnd");
    await page.waitForTimeout(700);
    ok((await activeIndex()) === t1, "a vertical touch pan does not move the flow (it scrolls the page)");
  }
  await mode("شبكة");
  ok(await page.locator('[data-products-display="grid"] li').count() === 6, "grid: six tiles");
  ok(await page.locator('[data-products-display="grid"] img').count() >= 5, "grid: photos are drawn");
  await shot("products-grid");
  await mode("قائمة");
  ok(await page.locator('[data-products-display="list"] li').count() === 6, "list: six rows");
  await shot("products-list");
  await page.reload({ waitUntil: "networkidle" });
  await page.waitForTimeout(900);
  ok(await page.locator('[data-products-display="list"]').count() === 1, "the choice is remembered after a reload");
  await mode("دوّار");
  // tapping the centre card opens the sheet
  await page.waitForTimeout(500);
  const sb = await page.locator("[data-cf-i][data-active='true']").boundingBox();
  await page.mouse.click(sb.x + sb.width / 2, sb.y + sb.height / 2);
  await page.waitForURL(/\/knowledge\/[a-z0-9]+$/, { timeout: 6000 }).catch(() => undefined);
  ok(/\/knowledge\/[a-z0-9]+$/.test(page.url()), "a tap on the middle card opens its sheet");

  console.log("== a sheet");
  await page.goto(`${BASE}/knowledge/${ids[0]}`, { waitUntil: "networkidle" });
  await page.waitForTimeout(1000);
  const order = await page.evaluate(() => {
    const pos = (sel) => { const e = document.querySelector(sel); return e ? e.getBoundingClientRect().top + window.scrollY : null; };
    const text = (t) => { const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT); let n; while ((n = w.nextNode())) if (n.textContent.includes(t)) return n.parentElement.getBoundingClientRect().top + window.scrollY; return null; };
    return { photos: pos("[data-sheet-photos]"), name: pos("h1"), price: pos('[aria-label="السعر"]'), faq: text("أسئلة الزباين"), feedback: pos("[data-sheet-feedback]") };
  });
  console.log("   order", JSON.stringify(order));
  ok(order.photos < order.name && order.name < order.price && order.price < order.faq && order.faq < order.feedback, "order: photos → name → price → questions → feedback last");
  ok(await page.getByText("ما في سعر بنظام الطلبات").count() === 0, "(this product has a price: no warning)");
  await shot("sheet-top");
  ok(await page.locator("[data-photos-display='big'] [data-photo-main]").count() === 1, "photos: «كبيرة + شريط» is the default");
  ok(await page.locator("[data-photos-display='big'] [role=tab]").count() >= 4, "photos: a strip of thumbnails");
  const bodyButtons = await page.locator("main button, [data-sheet-photos] button, [data-sheet-feedback] button").allInnerTexts();
  const rowWords = ["انسخي الصورة", "نزّليها", "شاركيها"];
  ok(rowWords.every((w) => !bodyButtons.some((b) => b.includes(w))), "no copy / download / share button anywhere under the pictures");
  ok(await page.locator("input[type=checkbox]").count() === 0 || await page.locator("[data-sheet-feedback] input[type=checkbox]").count() === 0, "no consent checkbox in the reading view");
  ok(await page.getByText("شيليها").count() === 0 && await page.getByText("اعتمدي").count() === 0 && await page.getByText("أضيفي رأي زبون").count() === 0, "no review tool («شيليها» / «اعتمدي» / add) in the reading view");

  // photos: other modes
  const photoSwitch = page.locator("[data-sheet-photos] [role=radiogroup]");
  await photoSwitch.getByRole("radio", { name: "دوّار" }).click(); await page.waitForTimeout(700);
  ok(await page.locator("[data-photos-display='flow'] [data-cover-flow]").count() === 1, "photos: the cover-flow");
  await shot("photos-flow");
  await photoSwitch.getByRole("radio", { name: "شبكة" }).click(); await page.waitForTimeout(500);
  ok(await page.locator("[data-photos-display='grid'] img").count() >= 4, "photos: grid");
  await shot("photos-grid");
  await photoSwitch.getByRole("radio", { name: "كبيرة + شريط" }).click(); await page.waitForTimeout(500);

  // full screen
  console.log("== full screen");
  await page.locator("[data-photo-main]").click();
  await page.waitForSelector("[data-lightbox]");
  await page.waitForTimeout(500);
  ok(await page.locator("[data-lightbox]").count() === 1, "a tap opens the viewer");
  const acts = await page.locator("[data-lightbox-actions] button").allInnerTexts();
  console.log("   actions:", acts.join(" | "));
  ok(acts.length === 4 && ["انسخي الصورة", "نزّليها", "شاركيها", "ابعتيها بالمحادثة"].every((w) => acts.some((a) => a.includes(w))), "ONE row of four buttons for the current picture");
  await shot("lightbox");
  const counter = () => page.locator("[data-lightbox] header span").first().innerText();
  const c0 = await counter();
  await page.keyboard.press("ArrowLeft");
  await page.waitForTimeout(500);
  ok((await counter()) !== c0, `the arrow key moves to the next picture (${c0} → ${await counter()})`);
  // swipe with the pointer
  const vp = await page.locator("[data-lightbox-viewport]").boundingBox();
  const c1 = await counter();
  await page.mouse.move(vp.x + vp.width * 0.3, vp.y + vp.height / 2);
  await page.mouse.down();
  for (let i = 1; i <= 10; i++) await page.mouse.move(vp.x + vp.width * 0.3 + i * 30, vp.y + vp.height / 2);
  await page.mouse.up();
  await page.waitForTimeout(600);
  ok((await counter()) !== c1, `a swipe moves to the neighbour (${c1} → ${await counter()})`);
  // double tap zoom
  const scaleOf = () => page.evaluate(() => Math.max(...[...document.querySelectorAll("[data-lightbox] [data-slide] > div")].map((i) => { const t = getComputedStyle(i).transform; return t === "none" ? 1 : +new DOMMatrixReadOnly(t).a.toFixed(2); })));
  const cx = vp.x + vp.width / 2, cy = vp.y + vp.height / 2;
  await page.mouse.click(cx, cy); await page.waitForTimeout(80); await page.mouse.click(cx, cy);
  await page.waitForTimeout(500);
  const z = await scaleOf();
  ok(z > 1.5, `a double tap zooms in (scale ${z})`);
  await shot("lightbox-zoom");
  await page.mouse.click(cx, cy); await page.waitForTimeout(80); await page.mouse.click(cx, cy);
  await page.waitForTimeout(500);
  ok((await scaleOf()) === 1, "a second double tap zooms back out");
  // pull down closes
  await page.mouse.move(cx, cy);
  await page.mouse.down();
  for (let i = 1; i <= 10; i++) await page.mouse.move(cx, cy + i * 26);
  await page.mouse.up();
  await page.waitForTimeout(700);
  ok(await page.locator("[data-lightbox]").count() === 0, "pulling the picture down closes the viewer");
  // escape
  await page.locator("[data-photo-main]").click();
  await page.waitForSelector("[data-lightbox]");
  await page.keyboard.press("Escape");
  await page.waitForTimeout(300);
  ok(await page.locator("[data-lightbox]").count() === 0, "Esc closes it");

  console.log("== feedback");
  const fb = page.locator("[data-sheet-feedback]");
  await fb.scrollIntoViewIfNeeded();
  ok((await fb.locator("[data-feedback-toggle]").innerText()).includes("6"), "«آراء الزباين (6)»: only the six approved ones are counted");
  ok(await page.locator("[data-feedback-display]").count() === 0, "it is folded at first");
  await fb.locator("[data-feedback-toggle]").click();
  await page.waitForTimeout(700);
  ok(await page.locator("[data-feedback-display='story']").count() === 1, "feedback: ستوري is the default");
  ok(await page.locator("[data-story-bars] > span").count() === 6, "story: six progress bars");
  await shot("feedback-story");
  const barsOn = () => page.locator("[data-story-bars] > span > span.w-full").count();
  const b0 = await barsOn();
  await fb.locator("[data-story-next]").click(); await page.waitForTimeout(300);
  ok((await barsOn()) === b0 + 1, "tapping the end side goes forward");
  await fb.locator("[data-story-prev]").click(); await page.waitForTimeout(300);
  ok((await barsOn()) === b0, "tapping the start side goes back");
  const fbSwitch = fb.locator("[role=radiogroup]");
  await fbSwitch.getByRole("radio", { name: "دوّار" }).click(); await page.waitForTimeout(800);
  ok(await page.locator("[data-feedback-display='flow'] [data-cover-flow]").count() === 1, "feedback: cover-flow");
  await shot("feedback-flow");
  await fbSwitch.getByRole("radio", { name: "شلال" }).click(); await page.waitForTimeout(900);
  ok(await page.locator("[data-feedback-display='masonry'] img").count() === 6, "feedback: masonry (شلال)");
  const crops = await page.evaluate(() => [...document.querySelectorAll("[data-feedback-display='masonry'] img")].filter((i) => { const r = i.getBoundingClientRect(); return i.naturalWidth && Math.abs(r.width / r.height - i.naturalWidth / i.naturalHeight) > 0.03; }).length);
  ok(crops === 0, "masonry never crops: every picture has its own proportions");
  await shot("feedback-masonry");
  await fbSwitch.getByRole("radio", { name: "قائمة" }).click(); await page.waitForTimeout(500);
  ok(await page.locator("[data-feedback-display='list'] li").count() === 6, "feedback: list");
  await shot("feedback-list");

  // select mode
  await fbSwitch.getByRole("radio", { name: "شلال" }).click(); await page.waitForTimeout(700);
  await fb.locator("[data-select-toggle]").click();
  await page.waitForTimeout(300);
  const items = fb.locator("[data-feedback-display='masonry'] li button");
  await items.nth(0).click(); await items.nth(2).click(); await items.nth(3).click();
  await page.waitForTimeout(300);
  ok(await fb.locator("[data-tick='on']").count() === 3, "select mode: three ticked");
  ok(await page.locator("[data-lightbox]").count() === 0, "select mode: a tap ticks, it does not open the viewer");
  const bar = await fb.locator("[data-feedback-actions]").innerText();
  ok(bar.includes("نزّلي صورة صورة") && bar.includes("اعمليهم صورة وحدة"), "the bar offers «نزّلي صورة صورة» and «اعمليهم صورة وحدة»");
  await shot("feedback-select");
  const downloads = [];
  page.on("download", (d) => downloads.push(d.suggestedFilename()));
  await fb.locator("[data-act-download-all]").click();
  await page.waitForTimeout(2500);
  ok(downloads.length === 3, `«نزّلي صورة صورة» downloaded one file per picture (${downloads.length})`);
  await fb.locator("[data-act-collage]").click();
  await page.waitForSelector("[data-collage-preview]", { timeout: 8000 }).catch(() => undefined);
  ok(await page.locator("[data-collage-preview] img").count() === 1, "«اعمليهم صورة وحدة» made one picture");
  await shot("feedback-collage");

  console.log("== edit mode");
  await page.evaluate(() => window.scrollTo(0, 0));
  await page.getByRole("button", { name: "تعديل" }).first().click();
  await page.waitForSelector("[data-media-editor]");
  await page.waitForTimeout(800);
  ok(await page.locator("[data-gallery-editor] li").count() >= 4, "edit: the photos are listed to reorder");
  ok(await page.locator("[data-cover-badge]").count() === 1, "edit: exactly one photo is the cover");
  ok(await page.locator("[data-make-cover]").count() >= 3, "edit: «خليها غلاف» on the others");
  ok(await page.getByText("الزبون موافق ننشرها").count() >= 6, "edit: the review tools are here (consent)");
  ok(await page.getByText("شيليها").count() >= 4, "edit: removing is here");
  await page.locator("[data-media-editor]").scrollIntoViewIfNeeded();
  await shot("edit");
  // «خليها غلاف» then drag-reorder
  const coverBefore = await page.locator("[data-gallery-editor] li").evaluateAll((els) => els.findIndex((e) => e.querySelector("[data-cover-badge]")));
  await page.locator("[data-make-cover]").nth(1).click();
  await page.waitForFunction((b) => [...document.querySelectorAll("[data-gallery-editor] li")].findIndex((e) => e.querySelector("[data-cover-badge]")) !== b, coverBefore, { timeout: 4000 }).catch(() => undefined);
  const coverAfter = await page.locator("[data-gallery-editor] li").evaluateAll((els) => els.findIndex((e) => e.querySelector("[data-cover-badge]")));
  ok(coverAfter !== coverBefore, `the cover moved to another photo (${coverBefore} → ${coverAfter})`);
  const firstId = () => page.locator("[data-gallery-editor] li").first().getAttribute("data-row-id");
  const idsBefore = await page.locator("[data-gallery-editor] li").evaluateAll((els) => els.map((e) => e.dataset.rowId));
  const lastHandle = page.locator("[data-drag-handle]").last();
  const hb = await lastHandle.boundingBox();
  const topRow = await page.locator("[data-gallery-editor] li").first().boundingBox();
  await page.mouse.move(hb.x + hb.width / 2, hb.y + hb.height / 2);
  await page.mouse.down();
  for (let s = 1; s <= 12; s++) await page.mouse.move(hb.x + hb.width / 2, hb.y + hb.height / 2 + (topRow.y + 4 - hb.y) * (s / 12));
  await page.mouse.up();
  await page.waitForTimeout(1000);
  const idsAfter = await page.locator("[data-gallery-editor] li").evaluateAll((els) => els.map((e) => e.dataset.rowId));
  ok(idsAfter[0] === idsBefore[idsBefore.length - 1], "dragging the last photo to the top reorders it");
  await shot("edit-reordered");

  console.log("== no-price warning (product without a price)");
  await page.goto(`${BASE}/knowledge/${ids[5]}`, { waitUntil: "networkidle" });
  await page.waitForTimeout(1000);
  ok(await page.getByText("ما في سعر بنظام الطلبات").count() === 1, "«ما في سعر بنظام الطلبات» is printed once");
  ok(await page.getByText("عبّيه هناك").count() === 1, "«عبّيه هناك» once");
  ok(await page.locator("[data-photos-display='big'] [role=tab]").count() === 0, "a single photo has no strip");
  await shot("sheet-noprice");

  console.log("errors:", errors.filter((e) => !/favicon|manifest/.test(e)));
  ok(errors.filter((e) => !/favicon|manifest|Failed to load resource|navigator.vibrate/.test(e)).length === 0, "no console errors");
  await browser.close();
  console.log(fails.length ? "FAILED: " + fails.length : "ALL OK");
  return fails.length;
}

(async () => {
  if (args.includes("--seed")) {
    fs.writeFileSync(IDS_FILE, JSON.stringify(await seed()));
    console.log("seeded; ids in", IDS_FILE);
    return;
  }
  const failed = await verify(JSON.parse(fs.readFileSync(IDS_FILE, "utf8")));
  process.exit(failed ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
