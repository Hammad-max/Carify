// Entry point for the Carify API.
//
// Identity is Firebase Auth: clients sign in with Firebase, then send the ID
// token in `Authorization: Bearer <token>` on every API call. The middleware
// in middleware/auth.js verifies the token cryptographically against the
// Firebase JWKS, so this server does not need a Firebase service-account
// private key.
//
// Mongo stores everything else (profile + business data). The user document
// is keyed by Firebase UID — no passwords here.
const path = require('path');
const fs = require('fs');
const express = require('express');
const app = require('./app');
const db = require('./config/db');
const migrations = require('./migrations/runner');
const mailer = require('./services/mailer');
const reminderMailer = require('./services/reminder-mailer');

// Last-line-of-defence: log and keep running on unexpected promise
// rejections / exceptions instead of letting Node terminate the process.
process.on('unhandledRejection', (reason) => {
    console.error('unhandledRejection:', reason);
});
process.on('uncaughtException', (err) => {
    console.error('uncaughtException:', err);
});

const port = Number(process.env.PORT) || 3000;

async function resolveMongoUri() {
    if (process.env.MONGO_URL) {
        return process.env.MONGO_URL;
    }
    // No Mongo configured → spin up an in-memory one for local dev/test so the
    // server runs out-of-the-box. State is lost on restart.
    const { MongoMemoryServer } = require('mongodb-memory-server');
    console.log('Starting in-memory MongoDB (set MONGO_URL to use a real one)...');
    const mongod = await MongoMemoryServer.create({
        instance: { dbName: 'carify' },
    });
    const uri = mongod.getUri();
    process.on('SIGINT', async () => {
        await mongod.stop();
        process.exit(0);
    });
    return uri;
}

(async () => {
    try {
        const uri = await resolveMongoUri();
        await db.init(uri);
        await migrations.run();

        // Outbound mail + the reminder-due sweep. `mailer.init()` reports
        // DISABLED and every send becomes a no-op when SMTP_* is unset, so an
        // unconfigured deployment still boots normally — it just doesn't mail.
        // Set REMINDER_SWEEP_DISABLED=1 to turn the sweep off entirely.
        mailer.init();
        if (process.env.REMINDER_SWEEP_DISABLED !== '1') {
            const mins = Number(process.env.REMINDER_SWEEP_INTERVAL_MIN) || 60;
            reminderMailer.start({ intervalMs: mins * 60 * 1000 });
        }

        // API health check — moved off `/` so the Flutter web bundle can own it.
        app.get('/healthz', (req, res) => {
            res.json({ status: true, message: 'Carify API up' });
        });

        // Serve the Flutter web build (built into ../build/web) as static
        // assets, with a SPA fallback that returns index.html for any
        // unmatched GET so client-side routing works.
        const webDir = path.resolve(__dirname, '..', 'build', 'web');
        if (fs.existsSync(webDir)) {
            console.log(`Serving Flutter web from ${webDir}`);
            app.use(express.static(webDir));
            app.get('*', (req, res, next) => {
                // Don't swallow API errors — only fall back for GETs that look
                // like SPA routes (no file extension, not /api/).
                if (req.method !== 'GET') return next();
                if (req.path.includes('.')) return next();
                res.sendFile(path.join(webDir, 'index.html'));
            });
        } else {
            console.warn(
                `Flutter web build not found at ${webDir}; run \`flutter build web\` from the project root.`);
        }

        app.listen(port, () => {
            console.log(`Server Listening on http://localhost:${port}`);
        });
    } catch (err) {
        console.error('Failed to start server:', err);
        process.exit(1);
    }
})();
