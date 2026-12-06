import { AR } from "./dict";

/** The product's name, from the dictionary (`app.name`) and from nowhere else: a dictionary without it is a broken build, so this stops loudly instead of writing a name of its own. */
export function appName(): string {
  const name = AR["app.name"];
  if (!name) throw new Error("app.name is missing from the dictionary");
  return name;
}
