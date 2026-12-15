import { NextResponse } from "next/server";
import { ForbiddenError, NotFoundError, ValidationError } from "@/server/auth";
import { ChunkedError } from "@/server/files/chunked";

/** What the piece-by-piece door tells for each thing the store refuses: the same words as the rest of the API (machine keys the screens translate). */
export function chunkedRefusal(err: unknown, target?: "chat" | "library"): never | NextResponse {
  if (!(err instanceof ChunkedError)) throw err;
  switch (err.kind) {
    case "bad_id":
    case "not_found":
      throw new NotFoundError("upload.not_found");
    case "too_many":
      throw new ForbiddenError("upload.too_many");
    case "too_large":
      throw new ForbiddenError(target === "library" ? "files.too_large" : "chat.f.too_large");
    case "empty":
      throw new ValidationError([{ path: "size", message: "chat.f.empty" }]);
    case "bad_piece":
      throw new ValidationError([{ path: "piece", message: "upload.bad_piece" }]);
    case "over":
      throw new ValidationError([{ path: "piece", message: "upload.over" }]);
    case "gap":
    case "incomplete":
      // where to go back to: the next byte the server wants
      return NextResponse.json({ error: "conflict", message: err.kind === "gap" ? "upload.bad_piece" : "upload.incomplete", received: err.received ?? 0 }, { status: 409 });
  }
}
