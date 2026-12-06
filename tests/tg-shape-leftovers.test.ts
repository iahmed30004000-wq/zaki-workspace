import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

/** The three places the phone still differed from the owner's pictures (2026-11-27): the bar over the chat list, over the settings and the profile, and the line under a name. */
const SRC = (p: string) => readFileSync(join(__dirname, "..", "src", ...p.split("/")), "utf8").replace(/\r\n/g, "\n");

describe("over the chat list: the name, then icons with no words", () => {
  const bar = SRC("components/chat/v2/phone/list-bar.tsx");
  const menu = SRC("components/chat/v2/list/list-menu.tsx");

  it("«☰», the notifications and the sliding day and night switch stand ON the bar (the owner, 28/11), not inside the «⋮»", () => {
    expect(bar).toContain("const tidy = tg && menu !== undefined && openDrawer !== null;");
    expect(bar).toContain("{tidy && openDrawer !== null ? (");
    expect(bar).toContain("<ThemeSwitch />");
    expect(bar).toContain("<ThemeOnBarContext.Provider value={tidy}>{menu}</ThemeOnBarContext.Provider>");
    expect(menu).not.toContain('data-list-menu-item="drawer"');
    expect(menu).not.toContain('data-list-menu-item="notifications"');
    expect(menu).toContain('.filter((item) => item !== "theme" || !themeOnBar)');
    // the bell is always there: nothing hides it while it has no count
    expect(bar).not.toContain("data-tg-quiet");
  });

  it("no three dots while the bottom bar is drawn (everything in them is reached from elsewhere), and never an empty menu", () => {
    expect(SRC("app/tg-phone.css")).toContain("[data-tg-phone][data-tg-bar] [data-chat-phone-bar] [data-list-menu] {\n    display: none;");
    expect(menu).toContain("if (items.length === 0) return null;");
  });

  it("the app's logo («Zaki Team») stands where the app's name was, one picture for every look, with the name kept for a screen reader", () => {
    expect(bar).toContain('{tidy && title === ct("chatui.phone.title") ? (');
    expect(bar).toContain('<span className="sr-only">{title}</span>');
    expect(bar).toContain("<ZakiMark");
    expect(bar).toContain("data-phone-logo");
    // the old wordmark drawing («ذكي» with the star) is no longer drawn here
    expect(bar).not.toContain("/brand/wordmark/");
    expect(bar).not.toContain("data-wordmark");
    expect(SRC("app/tg-phone.css")).toContain("[data-tg-phone] [data-chat-phone-bar] [data-phone-logo]");
    expect(SRC("app/tg-phone.css")).not.toContain("data-wordmark");
  });

  it("the word never touches the screen's edge, and no letter stands beside it", () => {
    expect(bar).toContain('"" : "px-3"');
    expect(bar).not.toContain("data-brand-mark");
  });
});

describe("the settings, the profile and a private chat's head", () => {
  it("the app's top bar steps aside on a phone for the settings (with the bottom bar) and the profile's page, which own the notch", () => {
    expect(SRC("components/settings-me/settings-frame.tsx")).toContain('{...(profileApart ? { "data-frame-bars": "hide-top" } : {})}');
    expect(SRC("components/profile/profile-screen.tsx")).toContain('data-profile-screen="" data-frame-bars="hide-top"');
  });

  it("only a PRIVATE chat loses «🔒 بينكم بس» under the name, and only on the phone look; a topic still says who reads it", () => {
    expect(SRC("components/chat/v2/pane/pane-header.tsx")).toContain('{...(header.kind === "DM" ? { "data-privacy-dm": "" } : {})}');
    expect(SRC("app/tg-phone.css")).toContain("[data-tg-phone] header[data-pane-header] [data-privacy-dm],");
  });
});
