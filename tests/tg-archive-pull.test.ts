import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ARCHIVE_PULL_ROW_SHARE, pullRevealsArchive } from "@/lib/chat/v2/phone/archive-pull";

/** Android hides the archive above the list and a pull of 0.85 of a row reveals it (G1 H-29, G4 GE-30). */
const SRC = (p: string) => readFileSync(join(__dirname, "..", "src", ...p.split("/")), "utf8");

describe("the pull that reveals the archive", () => {
  const rowPx = 70;
  it("needs 0.85 of a row, straight down, from the very top", () => {
    expect(ARCHIVE_PULL_ROW_SHARE).toBe(0.85);
    expect(pullRevealsArchive({ dy: 59, dx: 0, scrollTop: 0, rowPx })).toBe(false);
    expect(pullRevealsArchive({ dy: 60, dx: 0, scrollTop: 0, rowPx })).toBe(true);
    expect(pullRevealsArchive({ dy: 120, dx: 100, scrollTop: 0, rowPx })).toBe(false);
    expect(pullRevealsArchive({ dy: 120, dx: 10, scrollTop: 30, rowPx })).toBe(false);
    expect(pullRevealsArchive({ dy: -90, dx: 0, scrollTop: 0, rowPx })).toBe(false);
  });
});

describe("the archive's row on the phone", () => {
  const column = SRC("components/chat/v2/list/chat-list-column.tsx");
  it("is folded to nothing until the pull, and folds again with another folder", () => {
    expect(column).toContain("useArchivePull(tg, dkRows, ROW_HEIGHT_PHONE");
    expect(column).toContain("folded: !archiveShown");
    expect(column).toContain("useEffect(() => setArchiveShown(false), [folder])");
    expect(column).toContain('"data-archived-folded": ""');
    expect(column).toContain("height: folded ? 0");
  });
});
