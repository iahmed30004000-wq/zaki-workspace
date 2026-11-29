/**
 * The top of the chat list on a phone moves with the chats (the owner's video, 2026-11-29). From the top: the search pill and the stories («before»), the folders'
 * strip, then what scrolls away like a chat (the notifications' question, «المؤرشفة»: «after»). Scrolling moves them with the finger, pixel for pixel: the
 * «before» slides under the bar and fades, the folders rise with it and stay at the top, and the «after» goes on under the folders. Only scrolling back to the
 * list's top brings them out again. Nothing changes height, so a short list cannot jump. Pure.
 */
export const PILL_GONE_PX = 40;

export interface FoldShift {
  /** how far the pill, the stories and the folders have risen */
  a: number;
  /** how far what follows the folders has risen */
  b: number;
  /** 1 at the top, 0 once the pill and the stories are under the bar */
  fade: number;
  /** the search pill is away: the bar shows its search picture instead */
  pillGone: boolean;
}

export function foldShift(scrollTop: number, before: number, after: number): FoldShift {
  const top = Math.max(0, scrollTop);
  return {
    a: Math.min(top, before),
    b: Math.min(top, before + after),
    fade: before > 0 ? Math.max(0, 1 - top / before) : 1,
    pillGone: before > 0 && top >= Math.min(PILL_GONE_PX, before),
  };
}
