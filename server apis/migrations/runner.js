// Minimal in-house schema-migration runner.
//
// On backend boot we apply every file in `./files/*.js` exactly once, in
// lexical order. Applied filenames are recorded in the `_migrations`
// collection so future boots skip them.
//
// To add a migration: drop a file like `2026-05-20-add-foo-index.js` into
// `./files/` exporting `module.exports = async function up(db) { ... }`.
// `db` is the active Mongoose connection's underlying MongoDB Driver `db`
// handle (`mongoose.connection.db`) — works for both the in-memory dev DB
// and any `MONGO_URL`-backed instance.

const fs = require('fs');
const path = require('path');
const mongoose = require('mongoose');

async function run() {
    const db = mongoose.connection.db;
    if (!db) {
        console.warn('migrations: no active connection — skipping');
        return;
    }

    const dir = path.join(__dirname, 'files');
    if (!fs.existsSync(dir)) {
        return; // No migrations dir → nothing to apply
    }

    const ledger = db.collection('_migrations');
    const applied = new Set(
        (await ledger.find({}, { projection: { name: 1 } }).toArray())
            .map(r => r.name));

    const files = fs.readdirSync(dir)
        .filter(f => f.endsWith('.js'))
        .sort();

    for (const file of files) {
        if (applied.has(file)) continue;
        const fn = require(path.join(dir, file));
        if (typeof fn !== 'function') {
            console.warn(`migrations: ${file} does not export a function — skipping`);
            continue;
        }
        try {
            console.log(`migrations: applying ${file}`);
            await fn(db);
            await ledger.insertOne({ name: file, appliedAt: new Date() });
            console.log(`migrations: ✓ ${file}`);
        } catch (e) {
            console.error(`migrations: ✗ ${file}: ${e.message}`);
            throw e; // Halt boot — a failed migration is a correctness issue
        }
    }
}

module.exports = { run };
