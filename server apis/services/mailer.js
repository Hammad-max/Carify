'use strict';
// SMTP transport for outbound application mail.
//
// NOTE ON FIREBASE: password-reset / verify-email messages are sent by Firebase
// Auth's own hosted mailer (noreply@<project>.firebaseapp.com). That mailer is
// restricted to Firebase's own auth templates — there is no API, not even in
// the Admin SDK, to push an arbitrary message through it. So application mail
// like reminder notifications needs its own transport, which is this file.
//
// Configuration is entirely env-driven so no credential is ever committed:
//
//   SMTP_HOST     e.g. smtp.gmail.com
//   SMTP_PORT     465 (implicit TLS) or 587 (STARTTLS). Default 587.
//   SMTP_USER     the mailbox / API user
//   SMTP_PASS     app password or API key  <- never hardcode this
//   SMTP_FROM     From: header. Defaults to "Carify <SMTP_USER>".
//   SMTP_SECURE   'true' to force implicit TLS. Defaults to (port === 465).
//
// If SMTP_HOST/USER/PASS are not all present the mailer reports itself as
// DISABLED and every send is a no-op that returns false. It deliberately does
// NOT pretend to have sent anything — a caller can tell the difference, and
// the reason is logged once at boot.

const nodemailer = require('nodemailer');

let transport = null;
let disabledReason = null;

function config() {
    const host = process.env.SMTP_HOST;
    const user = process.env.SMTP_USER;
    const pass = process.env.SMTP_PASS;
    const port = Number(process.env.SMTP_PORT) || 587;
    const secure = process.env.SMTP_SECURE
        ? process.env.SMTP_SECURE === 'true'
        : port === 465;
    const from = process.env.SMTP_FROM || (user ? `Carify <${user}>` : null);
    return { host, port, user, pass, secure, from };
}

function init() {
    const { host, port, user, pass, secure } = config();
    const missing = [
        !host && 'SMTP_HOST',
        !user && 'SMTP_USER',
        !pass && 'SMTP_PASS',
    ].filter(Boolean);

    if (missing.length) {
        disabledReason = `missing ${missing.join(', ')}`;
        transport = null;
        console.warn(`mailer: DISABLED (${disabledReason}). `
            + 'Reminder emails will not be sent until these are set.');
        return false;
    }

    transport = nodemailer.createTransport({
        host, port, secure, auth: { user, pass },
    });
    disabledReason = null;
    console.log(`mailer: enabled via ${host}:${port} (secure=${secure}) as ${user}`);
    return true;
}

function isEnabled() {
    return transport !== null;
}

function status() {
    return isEnabled()
        ? `enabled (${config().host}:${config().port})`
        : `disabled — ${disabledReason || 'not initialised'}`;
}

// Proves the credentials actually authenticate, rather than waiting for the
// first real send to fail. Returns { ok, error }.
async function verify() {
    if (!transport) return { ok: false, error: disabledReason || 'not initialised' };
    try {
        await transport.verify();
        return { ok: true };
    } catch (e) {
        return { ok: false, error: e.message };
    }
}

// Returns true only when the message was actually handed to the SMTP server.
async function sendMail({ to, subject, text, html }) {
    if (!transport) return false;
    try {
        const info = await transport.sendMail({
            from: config().from, to, subject, text, html,
        });
        console.log(`mailer: sent to ${to} (${info.messageId})`);
        // Sandbox transports (e.g. Ethereal) capture instead of delivering and
        // expose the rendered message at a URL. Surface it so a demo run can
        // actually show the email. Real providers return undefined here.
        const preview = nodemailer.getTestMessageUrl && nodemailer.getTestMessageUrl(info);
        if (preview) console.log(`mailer: preview (not delivered) -> ${preview}`);
        return true;
    } catch (e) {
        console.error(`mailer: send to ${to} failed: ${e.message}`);
        return false;
    }
}

module.exports = { init, isEnabled, status, verify, sendMail };
