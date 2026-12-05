import { notFound } from "next/navigation";
import { getServerT } from "@/lib/i18n/server";
import { pageActor } from "@/app/(app)/_access";
import { DmMergeScreen } from "@/components/dm-merge/dm-merge-screen";

/**
 * «دمج المحادثات المكررة» — /owner/dm-merge. The OWNER rank's alone (the owner and his partners); everybody else gets «not found» and no menu offers it.
 * Reading writes nothing; the buttons call /api/chat/dm-merge/* (src/server/chat/dm-merge-admin.ts decides again on the server).
 */
export default async function DmMergePage() {
  const { actor } = await pageActor();
  if (!actor.isOwner) notFound();
  const { t } = getServerT();
  return (
    <div dir="rtl" className="mx-auto max-w-3xl space-y-4 p-4 sm:p-6">
      <h1 className="text-xl font-semibold tracking-tight">{t("dmmerge.title")}</h1>
      <DmMergeScreen />
    </div>
  );
}

export const dynamic = "force-dynamic";
