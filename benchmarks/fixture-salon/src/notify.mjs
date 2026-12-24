// Messages wait in the outbox; a separate worker delivers them.
export function sendEmail(ctx, to, subject, body) {
  ctx.data.outbox.push({ channel: "email", to, subject, body });
}

export function sendText(ctx, user, body) {
  if (user.phone) ctx.data.outbox.push({ channel: "sms", to: user.phone, body });
}

export function audit(ctx, user, action, subjectId) {
  ctx.data.audit.push({ at: ctx.now().toISOString(), userId: user.id, businessId: user.businessId, action, subjectId });
}
