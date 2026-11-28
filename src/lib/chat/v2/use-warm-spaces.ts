"use client";

import { useEffect } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { spaceQueryOptions } from "@/lib/chat/cache/queries";
import { WARM_SPACES } from "@/lib/chat/v2/phone/topics";
import { economyActive } from "@/lib/economy";

/** «شاشة المواضيع»: asks for the topics of the first spaces given, once each while the cache believes them (nothing in «وضع التوفير»). */
export function useWarmSpaces(ids: readonly string[]): void {
  const qc = useQueryClient();
  const warm = ids.slice(0, WARM_SPACES).join(" ");
  useEffect(() => {
    if (!warm || economyActive()) return;
    for (const id of warm.split(" ")) void qc.prefetchQuery(spaceQueryOptions(id));
  }, [warm, qc]);
}
