/**
 * The names of the months and the days, in ONE place: the site's dates (`format.ts`) and the Flutter app (`flutter.ts` writes them into the phone's
 * generated words) read these arrays, so a screen and the phone never say a date differently. Pure: no imports.
 */

/**
 * The Gregorian months under the names used in Jordan, Syria, Lebanon and Palestine. Replace the
 * array to switch to يناير / فبراير / ... everywhere at once.
 */
export const MONTHS: readonly string[] = [
  "كانون الثاني",
  "شباط",
  "آذار",
  "نيسان",
  "أيار",
  "حزيران",
  "تموز",
  "آب",
  "أيلول",
  "تشرين الأول",
  "تشرين الثاني",
  "كانون الأول",
];

/** Sunday first, as the calendar grid and the week of the goals start. */
export const WEEKDAYS_SHORT: readonly string[] = ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"];

export const WEEKDAYS_LONG: readonly string[] = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"];

/** The letters of the twelve-hour clock («6:49 م»): before and after noon. */
export const MERIDIEM_AM = "ص";
export const MERIDIEM_PM = "م";
