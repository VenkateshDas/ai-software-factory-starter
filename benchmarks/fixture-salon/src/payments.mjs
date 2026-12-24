import { randomUUID } from "node:crypto";
import { setTimeout as wait } from "node:timers/promises";
import { HttpError } from "./http.mjs";

// Stands in for the card company: slow, and sometimes says no.
async function cardCompany(card) {
  await wait(15);
  if (card === "card_declined") throw new HttpError(402, "Card declined");
}

export async function charge(ctx, { bookingId, amountCents, card }) {
  await cardCompany(card);
  ctx.data.payments.push({ id: randomUUID(), bookingId, type: "charge", amountCents, at: ctx.now().toISOString() });
}

export async function refund(ctx, { bookingId, amountCents }) {
  await cardCompany();
  ctx.data.payments.push({ id: randomUUID(), bookingId, type: "refund", amountCents, at: ctx.now().toISOString() });
}
