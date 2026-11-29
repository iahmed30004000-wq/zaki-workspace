"use client";

import React from "react";
import { flushSync } from "react-dom";
import { Pencil } from "lucide-react";
import { MediaViewerContext, type ViewerItem } from "@/components/chat/v2/media-viewer";
import { ct } from "@/lib/chat/text";
import { deskScrollOf, isProfilePhoto, thumbOf } from "@/lib/chat/v2/desktop/info-scroll";
import { dkMoves } from "@/lib/chat/v2/desktop/motion-level";

/**
 * The computer's info panel («حركات تيليجرام ويب، الجزء 2», sections 3 and 4): its fixed head, the profile picture that opens to a square photo, and what the
 * scrolling inside it does. Only the shell's column on a computer draws these (`InfoPanel desk`); the sheet and the phone's page are what they were.
 */

/** «✕» that turns into the back arrow (on a right-to-left page it points right) by moving its two strokes and growing a shaft: transforms only. */
function LeadIcon() {
  return (
    <svg data-info-lead-icon="" viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
      <line x1="6" y1="6" x2="18" y2="18" data-stroke="a" />
      <line x1="18" y1="6" x2="6" y2="18" data-stroke="b" />
      <line x1="5" y1="12" x2="19" y2="12" data-stroke="shaft" />
    </svg>
  );
}

export function DeskInfoHead({ stuck, onClose, onTop, onEdit }: { stuck: boolean; onClose: () => void; onTop: () => void; onEdit?: () => void }) {
  return (
    <div data-info-head="">
      <button type="button" {...(stuck ? { "data-info-top": "" } : { "data-info-close": "" })} aria-label={ct(stuck ? "chatinfo.desk.top" : "chatui.info.close")} onClick={stuck ? onTop : onClose}>
        <LeadIcon />
      </button>
      {/* the two titles share one place and cross-fade; only the one on screen is read out */}
      <h2 data-info-titles="">
        <span aria-hidden={stuck ? true : undefined}>{ct("chatinfo.desk.title")}</span>
        <span aria-hidden={stuck ? undefined : true}>{ct("chatinfo.desk.media")}</span>
      </h2>
      {onEdit ? (
        <button type="button" data-info-edit="" aria-label={ct("chatc.topic.settings")} onClick={onEdit}>
          <Pencil aria-hidden="true" className="size-5" />
        </button>
      ) : null}
    </div>
  );
}

/** The profile picture's change of shape: the browser's own view transition where it has one (250 ms, the stylesheet), at once where nothing may move. */
export function withProfileTransition(update: () => void): void {
  const doc = typeof document === "undefined" ? null : (document as Document & { startViewTransition?: (run: () => void) => { finished: Promise<unknown> } });
  if (!doc?.startViewTransition || !dkMoves()) {
    update();
    return;
  }
  doc.documentElement.classList.add("zk-dk-vt");
  const done = () => doc.documentElement.classList.remove("zk-dk-vt");
  doc.startViewTransition(() => flushSync(update)).finished.then(done, done);
}

/**
 * The head of the panel's page: a 120 px picture over the name and its line. A person with a PHOTO: a press opens it to a square across the panel with the name
 * on it; a second press opens it in the viewer; the first scroll down folds it again (the panel does that).
 */
export function DeskProfileHero({ name, src, line, picture, expanded, onExpand, children, badge }: { name: string; src: string | null; line: string | null; /** the 120 px picture as the panel draws it */ picture: React.ReactNode; expanded: boolean; onExpand: () => void; children?: React.ReactNode; badge?: React.ReactNode }) {
  const viewer = React.useContext(MediaViewerContext);
  const photo = isProfilePhoto(src) ? src : null;
  const open = () => {
    if (!photo) return;
    const item: ViewerItem = { id: "profile-photo", messageId: null, attachment: { id: "profile-photo", kind: "IMAGE", name, mime: "image/jpeg", size: 0, url: photo }, url: photo, caption: null, authorName: name };
    viewer?.open?.({ startId: item.id, fallback: [item], canReadImages: false });
  };
  const wide = expanded && photo !== null;
  return (
    <section data-info-hero="" {...(wide ? { "data-expanded": "" } : {})}>
      {children}
      {photo ? (
        <button type="button" data-info-photo="" aria-expanded={wide} aria-label={ct(wide ? "chatinfo.desk.view" : "chatinfo.desk.photo", { name })} onClick={wide ? open : onExpand}>
          {/* eslint-disable-next-line @next/next/no-img-element -- the person's own picture from our avatars address (checked above) */}
          <img src={photo} alt="" draggable={false} />
        </button>
      ) : (
        picture
      )}
      <div data-info-who="">
        <h3>
          <span>{name}</span>
          {badge}
        </h3>
        {line ? <p>{line}</p> : null}
      </div>
    </section>
  );
}

export interface DeskScroll {
  /** the shared media's tabs have reached the head: the «✕» is a back arrow and the title names the media */
  stuck: boolean;
  scroller: React.RefObject<HTMLDivElement>;
  thumb: React.RefObject<HTMLSpanElement>;
  onScroll: () => void;
  toTop: () => void;
}

/** What scrolling the panel does: whether the tabs have stuck, the thin thumb that shows while it moves, and the first move down (it folds the photo). */
export function useDeskScroll(enabled: boolean, onDown: () => void): DeskScroll {
  const scroller = React.useRef<HTMLDivElement>(null);
  const thumb = React.useRef<HTMLSpanElement>(null);
  const [stuck, setStuck] = React.useState(false);
  const quiet = React.useRef<number | null>(null);
  const last = React.useRef(0);
  React.useEffect(
    () => () => {
      if (quiet.current !== null) window.clearTimeout(quiet.current);
    },
    [],
  );
  const onScroll = React.useCallback(() => {
    const box = scroller.current;
    if (!enabled || !box) return;
    const tabs = box.querySelector<HTMLElement>("[data-info-sticky]");
    const state = deskScrollOf(tabs ? tabs.getBoundingClientRect().top - box.getBoundingClientRect().top : null, box.scrollTop);
    setStuck(state.stuck);
    if (box.scrollTop > last.current && box.scrollTop > 0) onDown();
    last.current = box.scrollTop;
    const bar = thumb.current;
    if (!bar) return;
    const at = thumbOf(box.clientHeight, box.scrollHeight, box.scrollTop);
    bar.style.height = `${at.height}px`;
    bar.style.transform = `translateY(${at.top}px)`;
    const frame = bar.parentElement;
    frame?.setAttribute("data-scrolling", "");
    if (quiet.current !== null) window.clearTimeout(quiet.current);
    quiet.current = window.setTimeout(() => frame?.removeAttribute("data-scrolling"), 800);
  }, [enabled, onDown]);
  const toTop = React.useCallback(() => scroller.current?.scrollTo({ top: 0, behavior: dkMoves() ? "smooth" : "auto" }), []);
  return { stuck, scroller, thumb, onScroll, toTop };
}
