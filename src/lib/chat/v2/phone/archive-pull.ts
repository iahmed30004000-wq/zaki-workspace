/**
 * Android hides «المحادثات المؤرشفة» above the list: a finger that pulls the list down from its very top, far enough, reveals it (the owner's order of
 * 2026-12-05; G1 H-29, G4 GE-30). The rule is pure: how far (0.85 of a row, Android's snap point), mostly downward, and only from the top.
 */
export const ARCHIVE_PULL_ROW_SHARE = 0.85;

export function pullRevealsArchive({ dy, dx, scrollTop, rowPx }: { dy: number; dx: number; scrollTop: number; rowPx: number }): boolean {
  if (scrollTop > 0) return false;
  if (dy < ARCHIVE_PULL_ROW_SHARE * rowPx) return false;
  return dy > Math.abs(dx) * 1.5;
}
