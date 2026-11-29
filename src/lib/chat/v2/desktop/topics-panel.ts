/**
 * A space's topics on a computer (the reference «تفكيك تيليجرام ويب», 5.5): the panel stands over the list, the list stays beside it as a strip of pictures,
 * and opening a space opens the topic the person was in last. «Last» belongs to the DEVICE (the browser's own storage): nothing new is stored on the server.
 * Pure but for the storage it is handed.
 */
export const DK_STRIP_PX = 80;

export const lastTopicKey = (userId: string, spaceId: string): string => `zk-dk-last-topic:${userId}:${spaceId}`;

type Box = Pick<Storage, "getItem" | "setItem">;

const deviceBox = (): Box | null => {
  try {
    return typeof window === "undefined" ? null : window.localStorage;
  } catch {
    return null;
  }
};

export function readLastTopic(userId: string, spaceId: string, box: Box | null = deviceBox()): string | null {
  try {
    return box?.getItem(lastTopicKey(userId, spaceId)) || null;
  } catch {
    return null;
  }
}

export function writeLastTopic(userId: string, spaceId: string, topicId: string, box: Box | null = deviceBox()): void {
  try {
    box?.setItem(lastTopicKey(userId, spaceId), topicId);
  } catch {
    // a full or closed storage only means the space opens without a topic next time
  }
}

/** The remembered topic, only if it is still one of the space's topics the person reads and it is not put away. */
export function topicToReopen(stored: string | null, rows: readonly { id: string; archived?: boolean; archivedByMe?: boolean }[]): string | null {
  if (!stored) return null;
  const row = rows.find((one) => one.id === stored);
  return row && !row.archived && !row.archivedByMe ? row.id : null;
}
