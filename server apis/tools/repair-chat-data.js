'use strict';
// Repairs the data damage left by deleting and recreating a Firebase account
// (and by the old one-directional /registerchat lookup).
//
// Fixes three things, in order:
//
//   1. DUPLICATE PROFILES — deleting a Firebase account does not delete its
//      Mongo profile, and signing in with the recreated account mints a new
//      uid, so `users` ends up with two rows for one email. `email` is not
//      unique in the schema, so email lookups (the support chat resolves the
//      admin this way) can return the dead row. Keeps the most recently
//      active profile per email.
//
//   2. ORPHANED CHATS — threads addressed to a stale uid that nobody
//      authenticates as any more. Their messages are invisible to everyone.
//      Re-points them at the surviving uid, which makes the lost
//      conversations reachable again.
//
//   3. DUPLICATE THREADS — {a,b} and {b,a} were separate rows while
//      /registerchat matched only one direction. Merges each pair into one
//      thread with messages in date order.
//
// DRY RUN BY DEFAULT — it prints a plan and changes nothing.
//   node tools/repair-chat-data.js            (report only)
//   node tools/repair-chat-data.js --apply    (write the changes)

const db = require('../config/db');
const User = require('../model/user.modal');
const Chat = require('../model/chat.modal');

const MONGO_URL = process.env.MONGO_URL || 'mongodb://127.0.0.1:27017/carify';
const APPLY = process.argv.includes('--apply');

const pairKey = (a, b) => [a, b].sort().join('||');

function msgTime(m) {
    const t = Date.parse(m && m.date);
    return Number.isNaN(t) ? 0 : t;
}

(async () => {
    await db.init(MONGO_URL);
    console.log(APPLY ? 'MODE: APPLY (writing changes)\n' : 'MODE: DRY RUN (no changes)\n');

    // ---- 1. duplicate profiles --------------------------------------------
    const users = await User.find({}).sort({ updatedAt: -1 });
    const byEmail = new Map();
    for (const u of users) {
        const key = (u.email || '').toLowerCase();
        if (!key) continue;
        if (!byEmail.has(key)) byEmail.set(key, []);
        byEmail.get(key).push(u);
    }

    const staleToLive = new Map(); // stale uid -> surviving uid
    let dupEmails = 0;
    for (const [email, rows] of byEmail) {
        if (rows.length < 2) continue;
        dupEmails++;
        const [live, ...stale] = rows; // sorted newest-first
        console.log(`DUPLICATE PROFILE  ${email}  (${rows.length} rows)`);
        console.log(`   keep   uid=${live.firebaseUid}  updated=${live.updatedAt.toISOString()}`);
        for (const s of stale) {
            console.log(`   remove uid=${s.firebaseUid}  updated=${s.updatedAt.toISOString()}`);
            staleToLive.set(s.firebaseUid, live.firebaseUid);
        }
    }
    if (!dupEmails) console.log('No duplicate profiles.');

    // ---- 2. orphaned chats -------------------------------------------------
    const chats = await Chat.find({});
    let repointed = 0;
    for (const c of chats) {
        let changed = false;
        if (staleToLive.has(c.uid)) { c.uid = staleToLive.get(c.uid); changed = true; }
        if (staleToLive.has(c.did)) { c.did = staleToLive.get(c.did); changed = true; }
        if (!changed) continue;
        repointed++;
        console.log(`RE-POINT CHAT      ${c._id}  -> uid=${c.uid.slice(0, 10)}.. `
            + `did=${c.did.slice(0, 10)}..  (${(c.c || []).length} message(s) recovered)`);
        if (APPLY) await c.save();
    }
    if (!repointed) console.log('No orphaned chats.');

    // ---- 3. duplicate threads ---------------------------------------------
    const fresh = APPLY ? await Chat.find({}) : chats;
    const groups = new Map();
    for (const c of fresh) {
        const k = pairKey(c.uid, c.did);
        if (!groups.has(k)) groups.set(k, []);
        groups.get(k).push(c);
    }
    let merged = 0;
    for (const [, rows] of groups) {
        if (rows.length < 2) continue;
        merged++;
        rows.sort((a, b) => String(a._id).localeCompare(String(b._id)));
        const [keep, ...drop] = rows;
        const all = rows.flatMap(r => r.c || []).sort((a, b) => msgTime(a) - msgTime(b));
        console.log(`MERGE THREADS      ${rows.length} rows for one conversation -> `
            + `${keep._id}  (${all.length} message(s) combined)`);
        if (APPLY) {
            keep.c = all;
            await keep.save();
            for (const d of drop) await Chat.findByIdAndDelete(d._id);
        }
    }
    if (!merged) console.log('No duplicate threads.');

    // profile deletions last, so the chat passes above could still read them
    if (APPLY && staleToLive.size) {
        for (const staleUid of staleToLive.keys()) {
            await User.deleteOne({ firebaseUid: staleUid });
        }
    }

    console.log(`\n--- ${APPLY ? 'APPLIED' : 'PLAN'} ---`);
    console.log(`  duplicate emails    : ${dupEmails}`);
    console.log(`  stale profiles      : ${staleToLive.size}`);
    console.log(`  chats re-pointed    : ${repointed}`);
    console.log(`  thread groups merged: ${merged}`);
    if (!APPLY && (dupEmails || repointed || merged)) {
        console.log('\nRe-run with --apply to write these changes.');
    }

    await db.connection.close();
    process.exit(0);
})().catch((e) => {
    console.error('repair failed:', e);
    process.exit(1);
});
