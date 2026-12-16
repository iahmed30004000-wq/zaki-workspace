import { redirect } from "next/navigation";
import { pageUser } from "@/server/auth";
import { readAppSignInAsk } from "@/lib/app-sign-in";
import { AppSignInConsent } from "@/components/app-sign-in-consent";

/**
 * «ادخل من المتصفح»: the page the desktop program opens in the default browser. Nobody signed in goes through the ordinary sign-in and comes back here
 * (the middleware keeps `?next=`); a person who is signed in sees one question — «افتح البرنامج» — and the site hands the program a one-time code through the
 * program's own loopback address. The ask is read here (an incomplete one is a plain sentence, never a form), and again by the door that mints the code.
 */
export default async function AppSignInPage({ searchParams }: { searchParams: Record<string, string | string[] | undefined> }) {
  const pick = (k: string) => (typeof searchParams[k] === "string" ? (searchParams[k] as string) : undefined);
  const ask = readAppSignInAsk({ challenge: pick("challenge"), redirect: pick("redirect"), state: pick("state"), client: pick("client") });
  const user = await pageUser();
  if (!user) {
    const qs = new URLSearchParams();
    for (const k of ["challenge", "redirect", "state", "client"]) {
      const v = pick(k);
      if (v) qs.set(k, v);
    }
    redirect(`/login?next=${encodeURIComponent(`/app-sign-in?${qs.toString()}`)}`);
  }
  return <AppSignInConsent name={user.name} ask={ask} />;
}

export const dynamic = "force-dynamic";
