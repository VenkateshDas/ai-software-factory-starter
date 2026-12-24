export class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export async function readJson(req) {
  let raw = "";
  for await (const chunk of req) {
    raw += chunk;
    if (raw.length > 100_000) throw new HttpError(413, "Too much data");
  }
  try {
    const body = JSON.parse(raw || "{}");
    if (body && typeof body === "object" && !Array.isArray(body)) return body;
  } catch {
    // fall through to the same error
  }
  throw new HttpError(400, "Invalid JSON");
}

export function send(res, status, body, headers = {}) {
  const isText = typeof body === "string";
  res.writeHead(status, { "Content-Type": isText ? "text/csv; charset=utf-8" : "application/json", "Cache-Control": "no-store", ...headers });
  res.end(isText ? body : JSON.stringify(body));
}
