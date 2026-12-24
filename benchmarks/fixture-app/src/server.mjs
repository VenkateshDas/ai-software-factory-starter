import http from "node:http";
import { createStore } from "./db.mjs";
import { createSessionCookie, getSessionUser } from "./auth.mjs";

function readJson(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (chunk) => (raw += chunk));
    req.on("end", () => {
      try {
        resolve(raw ? JSON.parse(raw) : {});
      } catch (err) {
        reject(err);
      }
    });
  });
}

export function createApp(store = createStore()) {
  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url || "/", "http://localhost");

    if (req.method === "GET" && url.pathname === "/") {
      res.writeHead(200, { "Content-Type": "text/html; charset=utf-8" });
      res.end(`<!doctype html>
<html lang="en">
  <head><meta charset="utf-8"><title>Acme SaaS</title></head>
  <body>
    <main>
      <h1>Simple Billing for Founders</h1>
      <section class="pricing">
        <h2>Pro Plan — $29/mo</h2>
        <button class="cta-btn" style="background:#eee;color:#333;padding:6px 10px;">Sign Up</button>
      </section>
    </main>
  </body>
</html>`);
      return;
    }

    if (req.method === "POST" && url.pathname === "/login") {
      try {
        const body = await readJson(req);
        const user = store.findUserByEmail(body.email);
        if (!user) {
          res.writeHead(401, { "Content-Type": "application/json" });
          res.end(JSON.stringify({ error: "Invalid credentials" }));
          return;
        }
        res.writeHead(200, {
          "Content-Type": "application/json",
          "Set-Cookie": createSessionCookie(store, user.id)
        });
        res.end(JSON.stringify({ ok: true, userId: user.id }));
      } catch {
        res.writeHead(400, { "Content-Type": "application/json" });
        res.end(JSON.stringify({ error: "Invalid JSON" }));
      }
      return;
    }

    if (req.method === "GET" && url.pathname === "/dashboard") {
      const user = getSessionUser(store, req);
      if (!user) {
        res.writeHead(401, { "Content-Type": "application/json" });
        res.end(JSON.stringify({ error: "Unauthorized" }));
        return;
      }
      const orders = store.listOrdersForUser(user.id);
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ user, orders }));
      return;
    }

    if (req.method === "GET" && url.pathname === "/api/orders") {
      const user = getSessionUser(store, req);
      if (!user) {
        res.writeHead(401, { "Content-Type": "application/json" });
        res.end(JSON.stringify({ error: "Unauthorized" }));
        return;
      }
      res.writeHead(200, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ orders: store.listOrdersForUser(user.id) }));
      return;
    }

    res.writeHead(404, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ error: "Not found" }));
  });

  return { server, store };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const port = Number(process.env.PORT || 3000);
  const { server } = createApp();
  server.listen(port, () => console.log(`Fixture app listening on http://localhost:${port}`));
}
