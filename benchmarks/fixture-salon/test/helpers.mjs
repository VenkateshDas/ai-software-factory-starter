import { mkdtemp, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { hashPassword } from "../src/auth.mjs";
import { createApp } from "../src/server.mjs";

const passwordHash = hashPassword("pw");
const person = (id, businessId, role, extra = {}) => ({ id, businessId, role, name: id, email: `${id}@example.com`, phone: "", passwordHash, ...extra });

// Two salons, as an older version of the app would have saved them.
export const oldData = () => ({
  businesses: [
    { id: "glow", name: "Glow", timeZone: "Pacific/Auckland" },
    { id: "fade", name: "Fade", timeZone: "America/New_York" }
  ],
  users: [
    person("olive", "glow", "owner"),
    person("sam", "glow", "staff"),
    person("sue", "glow", "staff"),
    person("cara", "glow", "customer", { phone: "+64 21 111 111" }),
    person("carl", "glow", "customer"),
    person("omar", "fade", "owner"),
    person("stan", "fade", "staff"),
    person("cody", "fade", "customer", { phone: "+1 212 555 0100" })
  ],
  services: [
    { id: "cut", businessId: "glow", name: "Haircut", minutes: 60, priceCents: 4999 },
    { id: "trim", businessId: "fade", name: "Trim", minutes: 30, priceCents: 2000 }
  ],
  bookings: []
});

export async function startApp(t, { data = oldData(), at = "2026-06-01T00:00:00Z", dataFile } = {}) {
  let time = new Date(at);
  if (!dataFile) {
    dataFile = join(await mkdtemp(join(tmpdir(), "bookwell-")), "data.json");
    await writeFile(dataFile, JSON.stringify(data));
  }
  const { server, ctx } = await createApp({ dataFile, now: () => new Date(time) });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  t.after(() => server.close());
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = async (cookie, method, path, body) => {
    const res = await fetch(base + path, { method, headers: { cookie: cookie ?? "" }, body: body === undefined ? undefined : JSON.stringify(body) });
    const text = await res.text();
    let json = null;
    try { json = JSON.parse(text); } catch { /* CSV */ }
    return { status: res.status, text, json, cookie: res.headers.get("set-cookie")?.split(";")[0] };
  };
  const as = async (id, password = "pw") => {
    const { cookie } = await call(null, "POST", "/api/login", { email: id.includes("@") ? id : `${id}@example.com`, password });
    return (method, path, body) => call(cookie, method, path, body);
  };
  return { ctx, dataFile, as, guest: (...args) => call(null, ...args), setTime: (iso) => { time = new Date(iso); } };
}

export const slot = (start, extra = {}) => ({ serviceId: "cut", staffId: "sam", start, card: "card_ok", ...extra });
