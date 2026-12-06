import { AR } from "@/lib/i18n/dict";

/**
 * The two e-mails of «افتح شركة جديدة» (src/server/services/registration.ts), as pure text. The product name is `app.name` of the dictionary,
 * the one place that holds it («Zaki Team», the owner's decision of 2026-12-06), never typed here; the same words go in the subject and the body.
 */
/** The name, from the dictionary and from nowhere else: a dictionary without it is a broken build, so this stops loudly instead of writing a name of its own. */
const NAME = (): string => {
  const name = AR["app.name"];
  if (!name) throw new Error("app.name is missing from the dictionary");
  return name;
};

/** Somebody asked to open a company with an address that already has an account here: told where to sign in, nothing created. */
export function knownAddressMail(base: string): { subject: string; text: string } {
  return {
    subject: `محاولة إنشاء شركة ببريدك على ${NAME()}`,
    text: [
      `في حدا طلب يفتح شركة جديدة على ${NAME()} بهالبريد، بس إلك حساب فيه من قبل.`,
      "",
      `إذا إنت، ادخل من هون: ${base}/login`,
      "وإذا نسيت كلمة المرور، اطلب من مالك شركتك يعيّنلك وحدة جديدة.",
      "",
      "إذا مش إنت، تجاهل هالرسالة. ما تغيّر شي بحسابك.",
    ].join("\n"),
  };
}

/** The one-time link that opens the company once it is confirmed. */
export function confirmMail(base: string, token: string): { subject: string; text: string } {
  return {
    subject: `أكّد بريدك لتفتح شركتك على ${NAME()}`,
    text: [
      "أهلًا،",
      "",
      `حتى نكمّل فتح شركتك على ${NAME()}، افتح هالرابط خلال 24 ساعة واضغط «تأكيد»:`,
      `${base}/register/confirm?token=${token}`,
      "",
      "إذا مش إنت اللي طلب، تجاهل هالرسالة وما رح ينعمل شي.",
    ].join("\n"),
  };
}
