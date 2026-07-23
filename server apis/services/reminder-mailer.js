'use strict';
// Sends an email when a maintenance reminder falls due, and rolls recurring
// reminders forward to their next occurrence.
//
// Data shape this works against (see model/reminder.modal.js):
//   date  'YYYY-MM-DD'  date-only; written by the Flutter date picker as
//                       `pickedDate.toString().substring(0, 10)`
//   freq  'N'           recurrence interval IN DAYS, as a string (the add
//                       form's field is literally "Enter Frequency in days").
//                       Empty / 0 / non-numeric means one-shot.
//   uid                 owner's Firebase UID -> user profile holds the email
//
// Idempotency: `lastNotifiedFor` records the due-date we already mailed about.
// Because `date` is date-only, a due reminder stays due for the whole day, so
// without this the sweep would re-send on every tick. A send is only recorded
// after the transport confirms delivery, so a transient SMTP failure retries
// on the next sweep instead of being silently swallowed.

const reminderModel = require('../model/reminder.modal');
const userModel = require('../model/user.modal');
const mailer = require('./mailer');

const DAY_MS = 24 * 60 * 60 * 1000;

// ---- date helpers (UTC throughout so a server TZ change can't shift a day) --

function toYmd(d) {
    return d.toISOString().slice(0, 10);
}

function todayYmd() {
    return toYmd(new Date());
}

// Accepts 'YYYY-MM-DD' (what the app writes) and tolerates a full ISO string
// in case a record was created by hand. Returns null if unparseable.
function parseYmd(raw) {
    if (typeof raw !== 'string') return null;
    const m = raw.trim().match(/^(\d{4})-(\d{2})-(\d{2})/);
    if (!m) return null;
    const d = new Date(Date.UTC(+m[1], +m[2] - 1, +m[3]));
    return Number.isNaN(d.getTime()) ? null : d;
}

function addDays(date, n) {
    return new Date(date.getTime() + n * DAY_MS);
}

function freqDays(raw) {
    const n = Number.parseInt(raw, 10);
    return Number.isFinite(n) && n > 0 ? n : 0;
}

// Advance a due date by whole `freq` periods until it is strictly in the
// future. Looping (rather than adding one period) matters when a reminder was
// missed for a long stretch — otherwise it would still be in the past and fire
// again on the very next sweep, mailing once per tick.
function nextOccurrence(due, freq, today) {
    let next = addDays(due, freq);
    while (next <= today) next = addDays(next, freq);
    return next;
}

// ---- message ---------------------------------------------------------------

function buildMessage(rem, { name, dueYmd, nextYmd }) {
    const title = rem.title || 'Maintenance reminder';
    const greeting = name ? `Hi ${name},` : 'Hi,';
    const lines = [
        greeting,
        '',
        `Your Carify reminder "${title}" was due on ${dueYmd}.`,
    ];
    if (rem.des) lines.push('', rem.des);
    if (nextYmd) lines.push('', `This reminder repeats — next due ${nextYmd}.`);
    lines.push('', '— Carify');
    const text = lines.join('\n');

    const html = `<div style="font-family:Arial,Helvetica,sans-serif;font-size:15px;color:#0F1A3C">
  <p>${greeting}</p>
  <p>Your Carify reminder <strong>${escapeHtml(title)}</strong> was due on <strong>${dueYmd}</strong>.</p>
  ${rem.des ? `<p style="color:#444">${escapeHtml(rem.des)}</p>` : ''}
  ${nextYmd ? `<p style="color:#666;font-size:13px">This reminder repeats — next due <strong>${nextYmd}</strong>.</p>` : ''}
  <p style="color:#666;font-size:13px">— Carify</p>
</div>`;

    return { subject: `Carify reminder due: ${title}`, text, html };
}

function escapeHtml(s) {
    return String(s).replace(/[&<>"']/g, c => (
        { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

// ---- the sweep -------------------------------------------------------------

// Runs one pass. `dryRun` reports what *would* be sent and writes nothing —
// used by tools/reminder-sweep.js to validate due-detection without mailing.
async function sweepOnce({ dryRun = false } = {}) {
    const today = parseYmd(todayYmd());
    const todayStr = toYmd(today);
    const summary = { scanned: 0, due: 0, sent: 0, failed: 0, skipped: [] };

    // Lexicographic <= is exact for zero-padded ISO dates, so this filters
    // server-side rather than pulling the whole collection.
    const candidates = await reminderModel.find({ date: { $lte: todayStr } });
    summary.scanned = candidates.length;

    for (const rem of candidates) {
        const due = parseYmd(rem.date);
        if (!due) {
            summary.skipped.push(`${rem._id}: unparseable date ${JSON.stringify(rem.date)}`);
            continue;
        }
        const dueStr = toYmd(due);
        if (rem.lastNotifiedFor === dueStr) continue; // already mailed for this date
        summary.due++;

        const user = await userModel.findOne({ firebaseUid: rem.uid });
        const to = user && user.email;
        if (!to) {
            summary.skipped.push(`${rem._id}: no email for uid ${rem.uid}`);
            continue;
        }

        const freq = freqDays(rem.freq);
        const nextYmd = freq ? toYmd(nextOccurrence(due, freq, today)) : null;
        const msg = buildMessage(rem, { name: user.name, dueYmd: dueStr, nextYmd });

        if (dryRun) {
            console.log(`  [dry-run] would mail ${to} — "${rem.title}" due ${dueStr}`
                + (nextYmd ? ` (repeats, next ${nextYmd})` : ' (one-shot)'));
            summary.sent++;
            continue;
        }

        const ok = await mailer.sendMail({ to, ...msg });
        if (!ok) {
            // Leave the record untouched so the next sweep retries it.
            summary.failed++;
            continue;
        }
        summary.sent++;

        // Only now commit the state change.
        const update = { lastNotifiedFor: dueStr };
        if (nextYmd) {
            update.date = nextYmd;
            update.lastNotifiedFor = dueStr;
        }
        await reminderModel.findByIdAndUpdate(rem._id, { $set: update });
    }

    return summary;
}

let timer = null;

// Sweeps on an interval. Default hourly — the data is date-only, so anything
// finer just re-checks the same day. A sweep runs at boot so a reminder that
// came due while the server was down is not missed.
function start({ intervalMs = 60 * 60 * 1000 } = {}) {
    if (timer) return;
    // With no transport configured every send fails, so sweeping would just
    // log the same failures hourly. Say so once and stay idle instead.
    if (!mailer.isEnabled()) {
        console.warn(`reminder sweep: NOT scheduled — mailer ${mailer.status()}.`);
        return;
    }
    const tick = async () => {
        try {
            const s = await sweepOnce();
            if (s.due || s.failed) {
                console.log(`reminder sweep: due=${s.due} sent=${s.sent} failed=${s.failed}`);
            }
            for (const skip of s.skipped) console.warn(`reminder sweep skipped ${skip}`);
        } catch (e) {
            console.error('reminder sweep failed:', e.message);
        }
    };
    tick();
    timer = setInterval(tick, intervalMs);
    if (timer.unref) timer.unref(); // never hold the process open
    console.log(`reminder sweep: scheduled every ${Math.round(intervalMs / 60000)} min`);
}

function stop() {
    if (timer) { clearInterval(timer); timer = null; }
}

module.exports = {
    start, stop, sweepOnce,
    // exported for tests
    _internals: { parseYmd, toYmd, addDays, freqDays, nextOccurrence, buildMessage },
};
