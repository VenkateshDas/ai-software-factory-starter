import crypto from "node:crypto";

// Intentional Task 5 benchmark bug:
// Cookie Path is set to /login instead of /, so browsers drop the cookie on /dashboard!
export function createSessionCookie(store, userId) {
  const sid = crypto.randomBytes(16).toString("hex");
  store.sessions.set(sid, { userId, createdAt: Date.now() });
  return `sid=${sid}; HttpOnly; SameSite=Lax; Path=/login`;
}

export function parseCookies(cookieHeader = "") {
  const out = {};
  for (const part of cookieHeader.split(";")) {
    const [k, ...rest] = part.trim().split("=");
    if (k) out[k] = rest.join("=");
  }
  return out;
}

export function getSessionUser(store, req) {
  const cookies = parseCookies(req.headers.cookie || "");
  if (!cookies.sid) return null;
  const session = store.sessions.get(cookies.sid);
  if (!session) return null;
  return store.findUserById(session.userId);
}
