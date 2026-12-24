import { randomUUID } from "node:crypto";
import { HttpError } from "./http.mjs";
import { audit, sendEmail, sendText } from "./notify.mjs";
import { charge } from "./payments.mjs";

function slotTaken(ctx, staffId, start) {
  return ctx.data.bookings.some((b) => b.staffId === staffId && b.status === "booked" && b.start === start);
}

export async function createBooking(ctx, user, { serviceId, staffId, start, card }) {
  const service = ctx.data.services.find((s) => s.id === serviceId && s.businessId === user.businessId);
  const staff = ctx.data.users.find((u) => u.id === staffId && u.businessId === user.businessId && u.role !== "customer");
  if (!service || !staff) throw new HttpError(404, "Service or staff member not found");
  const when = new Date(start);
  if (typeof start !== "string" || Number.isNaN(when.getTime()) || when <= ctx.now()) throw new HttpError(400, "Choose a time in the future");
  if (slotTaken(ctx, staffId, when.toISOString())) throw new HttpError(409, "That time is taken");

  const booking = {
    id: randomUUID(),
    businessId: user.businessId,
    customerId: user.id,
    serviceId,
    staffId,
    start: when.toISOString(),
    minutes: service.minutes,
    priceCents: service.priceCents,
    status: "booked"
  };
  await charge(ctx, { bookingId: booking.id, amountCents: booking.priceCents, card });
  ctx.data.bookings.push(booking);
  audit(ctx, user, "booking.created", booking.id);
  sendEmail(ctx, user.email, "You're booked", `${service.name} on ${booking.start}`);
  sendText(ctx, user, `Booked: ${service.name}`);
  await ctx.save();
  return booking;
}

export function listBookings(ctx, user) {
  const inSalon = ctx.data.bookings.filter((b) => b.businessId === user.businessId);
  return user.role === "customer" ? inSalon.filter((b) => b.customerId === user.id) : inSalon;
}

// What one staff member has on a given day.
export function schedule(ctx, user, date) {
  return ctx.data.bookings
    .filter((b) => b.staffId === user.id && b.status === "booked" && b.start.startsWith(date))
    .sort((a, b) => a.start.localeCompare(b.start));
}
