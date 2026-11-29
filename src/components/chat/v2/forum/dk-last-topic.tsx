"use client";

import { useEffect, useRef } from "react";
import { useRouter } from "next/navigation";
import { useChatSpace } from "@/lib/chat/cache/selectors";
import { readLastTopic, topicToReopen } from "@/lib/chat/v2/desktop/topics-panel";
import { chatHref } from "@/lib/chat/v2/routes";

/**
 * A space opened on a computer opens the topic the person was in last (the reference 5.5). Drawn only on the space's own address, once the browser knows the
 * screen's shape; it waits for the space's topics, and does nothing when there is no such topic any more. `replace`, so «back» leaves the space.
 */
export function DkReopenLastTopic({ userId, spaceId }: { userId: string; spaceId: string }) {
  const router = useRouter();
  const { rows, isPending } = useChatSpace(spaceId);
  const done = useRef<string | null>(null);
  useEffect(() => {
    if (isPending || done.current === spaceId) return;
    done.current = spaceId;
    const id = topicToReopen(readLastTopic(userId, spaceId), rows);
    if (id) router.replace(chatHref.conversation(id), { scroll: false });
  }, [isPending, rows, router, spaceId, userId]);
  return null;
}
