export function academyMoney(amount: string, currency: string | null = "NGN") {
  return new Intl.NumberFormat("en-NG", {style:"currency", currency: currency || "NGN"}).format(Number(amount));
}
export function academyLabel(...parts: (string | null | undefined)[]) {
  return parts.filter(Boolean).join(" — ");
}
