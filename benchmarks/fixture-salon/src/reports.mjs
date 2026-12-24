export function dailyReport(ctx, user, date) {
  const bookings = ctx.data.bookings.filter(
    (b) => b.businessId === user.businessId && b.status === "booked" && new Date(b.start).toISOString().slice(0, 10) === date
  );
  return { date, bookings: bookings.length, revenueCents: bookings.reduce((sum, b) => sum + b.priceCents, 0) };
}

const cell = (value) => {
  const text = String(value ?? "");
  const safe = /^[=+\-@\t\r]/.test(text) ? `'${text}` : text;
  return `"${safe.replaceAll('"', '""')}"`;
};

export function customersCsv(ctx, user) {
  const customers = ctx.data.users.filter((u) => u.businessId === user.businessId && u.role === "customer");
  return ["name,email,phone", ...customers.map((c) => [c.name, c.email, c.phone].map(cell).join(","))].join("\n") + "\n";
}
