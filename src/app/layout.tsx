import type { Metadata, Viewport } from "next";
import { cookies } from "next/headers";
import { IBM_Plex_Sans_Arabic, Lalezar } from "next/font/google";
import localFont from "next/font/local";
import "./globals.css";
// the computer's look, 768 px and wider only (tests/desktop-freeze.test.ts keeps it away from the phone)
import "./desktop.css";
import { Providers } from "./providers";
import { DECOR_COOKIE, THEME_COOKIE, decorLevelOf, rootThemeAttributes, themeOf } from "@/lib/themes/registry";
import { themeColorOf } from "@/lib/themes/palettes";
import { bootScript } from "@/lib/themes/boot";
import { DIGITS_COOKIE, digitsOf } from "@/lib/digits";
import { WALLPAPER_ATTR, WALLPAPER_COOKIE, parseWallpaperCookie, wallpaperCss } from "@/lib/chat/wallpaper";
import { AR } from "@/lib/i18n/dict";

/** The body face of every theme. */
const plex = IBM_Plex_Sans_Arabic({
  subsets: ["arabic", "latin"],
  weight: ["400", "500", "600", "700"],
  display: "swap",
  variable: "--font-plex",
});

/**
 * The title face of «ليل», «نهار» and «إسلامي ملحمي» (h1-h3 through --font-display, see palettes.ts).
 * Self-hosted (public/fonts, SIL OFL — reem-kufi-OFL.txt beside it). Preloaded (WP-UI2 item 6):
 * when somebody opens the app on an Islamic theme the titles are the first thing painted, and a
 * late display face swaps visibly; 24 KB preloaded is cheaper than the flash. No size-adjusted
 * fallback: while it loads, a title is drawn in Plex.
 */
const reem = localFont({
  src: "../../public/fonts/reem-kufi-var.woff2",
  weight: "400 700",
  display: "swap",
  preload: true,
  variable: "--font-reem",
  adjustFontFallback: false,
});

/**
 * The wordmark face of «نجمة وطريق»: «ذكي» in a heavy Arabic display face (SIL OFL). Like Plex it is
 * fetched once at BUILD time by next/font and served from this site: a visitor's browser never asks Google.
 * Not preloaded: only the wordmark wears it (`font-brand`).
 */
const lalezar = Lalezar({
  subsets: ["arabic"],
  weight: "400",
  display: "swap",
  preload: false,
  variable: "--font-lalezar",
});

/** The name of the app: `app.name` of the dictionary, the one place that holds it (the fallback only satisfies the type of an index read). */
const APP_NAME = AR["app.name"] ?? "Zaki Team";

export const metadata: Metadata = {
  title: { default: APP_NAME, template: `%s · ${APP_NAME}` },
  description: "مساحة عمل فريقك: المهام والمشاريع والدردشة والملفات في مكان واحد.",
  appleWebApp: { capable: true, title: APP_NAME, statusBarStyle: "default" },
  formatDetection: { telephone: false, address: false, email: false, date: false },
};

/** C4.1: «تلقائي حسب الجهاز» and the text size, finished in the browser before the first paint (src/lib/themes/boot.ts). */
const BOOT = bootScript();

/** The chat wallpaper library as style rules (one place, `src/lib/chat/wallpaper-config.ts`): each option by its key on <html>, and the default of each look. */
const WALLPAPER_RULES = wallpaperCss();

/** The theme and decoration level this browser chose (cookies; anything unknown is the default). */
function chosen() {
  const store = cookies();
  return {
    theme: themeOf(store.get(THEME_COOKIE)?.value),
    decor: decorLevelOf(store.get(DECOR_COOKIE)?.value),
    digits: digitsOf(store.get(DIGITS_COOKIE)?.value),
    wallpaper: parseWallpaperCookie(store.get(WALLPAPER_COOKIE)?.value),
  };
}

/** The browser bar wears the chosen theme's page colour. */
export function generateViewport(): Viewport {
  // viewportFit "cover" lets env(safe-area-inset-*) work on iPhones with a notch or a home bar (the bottom bar and sheets use it)
  // the scale is fixed at 1 (the owner, 2026-11-04: the installed app zoomed in and out by itself, on a double tap, a pinch or a focus on a
  // field, and left the page cut at its edges): a workspace is used like an app, the text size is the phone's own font size
  // interactiveWidget "resizes-content": when the keyboard opens, the page shrinks instead of the
  // bottom bar sliding under it, so the composer and the bottom bar stay reachable
  return { width: "device-width", initialScale: 1, minimumScale: 1, maximumScale: 1, userScalable: false, viewportFit: "cover", interactiveWidget: "resizes-content", themeColor: themeColorOf(chosen().theme) };
}

/**
 * The theme is painted on the SERVER: `data-theme` (and the `dark` class for a dark theme) on
 * <html> from the `zaki_theme` cookie, so the first frame is already right and no script is needed.
 * Dialogs and menus inherit it from <html>.
 */
export default function RootLayout({ children }: { children: React.ReactNode }) {
  const { theme, decor, digits, wallpaper } = chosen();
  const attrs = rootThemeAttributes(theme, decor);
  const className = [plex.variable, reem.variable, lalezar.variable, attrs.dark ? "dark" : ""].filter(Boolean).join(" ");
  return (
    <html lang="ar" dir="rtl" data-theme={attrs["data-theme"]} data-decor={attrs["data-decor"]} data-digits={digits} {...(wallpaper ? { [WALLPAPER_ATTR]: wallpaper } : {})} className={className} suppressHydrationWarning>
      <body>
        <Providers theme={theme} decor={decor} digits={digits}>
          {/* the chat wallpaper library as rules (the browser's choice is `data-chat-wp` on <html>) */}
          <style id="zk-chat-wp" dangerouslySetInnerHTML={{ __html: WALLPAPER_RULES }} />
          {/* the first thing in the page: «تلقائي حسب الجهاز» (prefers-color-scheme) and the person's text size, before anything is drawn */}
          <script id="zk-boot" dangerouslySetInnerHTML={{ __html: BOOT }} />
          {children}
        </Providers>
      </body>
    </html>
  );
}
