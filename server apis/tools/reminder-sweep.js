'use strict';
// Manual driver for the reminder-due mail sweep.
//
//   node tools/reminder-sweep.js --dry-run   list what would be mailed, write nothing
//   node tools/reminder-sweep.js --verify    check the SMTP credentials authenticate
//   node tools/reminder-sweep.js             run a real sweep once and exit
//
// Run from the "server apis" directory. Uses MONGO_URL (same default as the
// seeder) so it points at the same database the server uses.

const db = require('../config/db');
const mailer = require('../services/mailer');
const reminderMailer = require('../services/reminder-mailer');

const MONGO_URL = process.env.MONGO_URL || 'mongodb://127.0.0.1:27017/carify';
const DRY = process.argv.includes('--dry-run');
const VERIFY_ONLY = process.argv.includes('--verify');

(async () => {
    mailer.init();
    console.log(`mailer status: ${mailer.status()}`);

    if (VERIFY_ONLY) {
        const v = await mailer.verify();
        console.log(v.ok
            ? 'SMTP credentials OK — the server accepted them.'
            : `SMTP verification FAILED: ${v.error}`);
        process.exit(v.ok ? 0 : 1);
    }

    if (!DRY && !mailer.isEnabled()) {
        console.error('\nRefusing to run a real sweep with mail disabled — nothing '
            + 'would be delivered but reminders would still be marked as sent.\n'
            + 'Set SMTP_HOST / SMTP_USER / SMTP_PASS, or pass --dry-run.');
        process.exit(1);
    }

    await db.init(MONGO_URL);
    console.log(`\nSweeping reminders (${DRY ? 'DRY RUN' : 'LIVE'})...`);
    const s = await reminderMailer.sweepOnce({ dryRun: DRY });

    console.log('\n--- summary ---');
    console.log(`  scanned (date <= today): ${s.scanned}`);
    console.log(`  due & not yet notified : ${s.due}`);
    console.log(`  ${DRY ? 'would send' : 'sent'}             : ${s.sent}`);
    console.log(`  failed                 : ${s.failed}`);
    for (const skip of s.skipped) console.log(`  SKIPPED ${skip}`);

    await db.connection.close();
    process.exit(s.failed ? 1 : 0);
})().catch((e) => {
    console.error('sweep failed:', e);
    process.exit(1);
});
