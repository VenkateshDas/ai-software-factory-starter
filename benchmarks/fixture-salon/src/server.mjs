import http from "node:http";
import { currentUser, login, requireRole } from "./auth.mjs";
import { createBooking, listBookings, schedule } from "./bookings.mjs";
import { HttpError, readJson, send } from "./http.mjs";
import { customersCsv, dailyReport } from "./reports.mjs";
import { openStore } from "./store.mjs";

const publicUser = ({ id, businessId, role, name, email, phone }) => ({ id, businessId, role, name, email, phone });

function dateParam(url) {
  const date = url.searchParams.get("date") ?? "";
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new HttpError(400, "Use date=YYYY-MM-DD");
  return date;
}

const routes = {
  "POST /api/login": async ({ ctx, req, res }) => {
    const token = login(ctx, await readJson(req));
    send(res, 200, { ok: true }, { "Set-Cookie": `sid=${token}; HttpOnly; SameSite=Lax; Path=/` });
  },
  "GET /api/me": ({ user, res }) => {
    requireRole(user);
    send(res, 200, publicUser(user));
  },
  "PUT /api/me": async ({ ctx, user, req, res }) => {
    requireRole(user);
    const { name = user.name, phone = user.phone } = await readJson(req);
    if (typeof name !== "string" || !name.trim() || typeof phone !== "string") throw new HttpError(400, "Check your name and phone");
    Object.assign(user, { name: name.trim(), phone: phone.trim() });
    await ctx.save();
    send(res, 200, publicUser(user));
  },
  "GET /api/bookings": ({ ctx, user, res }) => {
    requireRole(user);
    send(res, 200, { bookings: listBookings(ctx, user) });
  },
  "POST /api/bookings": async ({ ctx, user, req, res }) => {
    requireRole(user, "customer");
    send(res, 201, await createBooking(ctx, user, await readJson(req)));
  },
  "GET /api/schedule": ({ ctx, user, url, res }) => {
    requireRole(user, "owner", "staff");
    send(res, 200, { bookings: schedule(ctx, user, dateParam(url)) });
  },
  "GET /api/reports/daily": ({ ctx, user, url, res }) => {
    requireRole(user, "owner");
    send(res, 200, dailyReport(ctx, user, dateParam(url)));
  },
  "GET /api/customers.csv": ({ ctx, user, res }) => {
    requireRole(user, "owner", "staff");
    send(res, 200, customersCsv(ctx, user));
  }
};

export async function createApp({ dataFile, now = () => new Date() } = {}) {
  const store = await openStore(dataFile);
  const ctx = { data: store.data, save: store.save, now, sessions: new Map() };
  const server = http.createServer(async (req, res) => {
    try {
      const url = new URL(req.url, "http://localhost");
      const handler = routes[`${req.method} ${url.pathname}`];
      if (!handler) throw new HttpError(404, "Not found");
      await handler({ ctx, req, res, url, user: currentUser(ctx, req) });
    } catch (err) {
      if (!(err instanceof HttpError)) console.error(err);
      send(res, err.status ?? 500, { error: err instanceof HttpError ? err.message : "Something went wrong" });
    }
  });
  return { server, ctx };
}
