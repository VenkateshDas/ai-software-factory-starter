import { randomBytes, randomUUID, scryptSync, timingSafeEqual } from "node:crypto";
import { HttpError } from "./http.mjs";

export function hashPassword(password) {
  const salt = randomBytes(16).toString("hex");
  return `${salt}:${scryptSync(password, salt, 32).toString("hex")}`;
}

function passwordMatches(password, stored) {
  const [salt, hash] = stored.split(":");
  return timingSafeEqual(scryptSync(String(password), salt, 32), Buffer.from(hash, "hex"));
}

export function createUser(ctx, { businessId, role, name, email, password, phone = "" }) {
  const user = { id: randomUUID(), businessId, role, name, email: email.toLowerCase(), phone, passwordHash: hashPassword(password) };
  ctx.data.users.push(user);
  return user;
}

export function login(ctx, { email, password }) {
  const user = ctx.data.users.find((u) => u.email === String(email).toLowerCase());
  if (!user || !passwordMatches(password, user.passwordHash)) throw new HttpError(401, "Wrong email or password");
  const token = randomBytes(24).toString("hex");
  ctx.sessions.set(token, user.id);
  return token;
}

export function currentUser(ctx, req) {
  const token = /(?:^|;\s*)sid=([^;]+)/.exec(req.headers.cookie ?? "")?.[1];
  return ctx.data.users.find((u) => u.id === ctx.sessions.get(token)) ?? null;
}

export function requireRole(user, ...roles) {
  if (!user) throw new HttpError(401, "Please sign in");
  if (roles.length && !roles.includes(user.role)) throw new HttpError(403, "Not allowed");
}
