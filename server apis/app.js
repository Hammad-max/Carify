const express = require("express");
const bodyParser = require("body-parser");
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');

const UserRoute = require("./routers/user.route");
const carRoute = require("./routers/car.route");
const reminderRoute = require("./routers/reminder.route");
const chatRoute = require("./routers/chat.route");
const productRoute = require("./routers/product.route");
const cartRoute = require("./routers/cart.route");

const app = express();

// Standard hardening for a public-facing JSON API.
// `helmet` sets sensible default security headers; CSP is left out because
// it would conflict with the Flutter web bundle's inline bootstrapper.
app.use(helmet({ contentSecurityPolicy: false }));

// Body parsing — capped at 1 MB; uploads go directly to Cloudinary, not here.
app.use(bodyParser.json({ limit: '1mb' }));

app.use(cors());

// Rate-limit. Defaults are loose enough for an active power user (e.g. a
// shopkeeper posting dozens of products) and the demo seeder, but still
// tight enough to make a runaway script or naive scraper visible.
// Override per-env: RATE_LIMIT_GENERAL_MAX, RATE_LIMIT_WRITE_MAX (per 15-min
// window). Set RATE_LIMIT_DISABLED=1 to skip limiting entirely (e.g. on a
// trusted internal network).
const RL_DISABLED = process.env.RATE_LIMIT_DISABLED === '1';
const GENERAL_MAX = parseInt(process.env.RATE_LIMIT_GENERAL_MAX, 10) || 1000;
const WRITE_MAX = parseInt(process.env.RATE_LIMIT_WRITE_MAX, 10) || 400;

if (!RL_DISABLED) {
    const generalLimiter = rateLimit({
        windowMs: 15 * 60 * 1000,
        max: GENERAL_MAX,
        standardHeaders: true,
        legacyHeaders: false,
        message: { status: false, message: 'Too many requests — slow down' },
    });
    const writeLimiter = rateLimit({
        windowMs: 15 * 60 * 1000,
        max: WRITE_MAX,
        standardHeaders: true,
        legacyHeaders: false,
        message: { status: false, message: 'Too many writes — slow down' },
    });

    app.use(generalLimiter);

    // Stricter limiter on the routes that create rows; mounted *before* the
    // router so it sees the path-prefixed URL.
    const WRITE_PATHS = [
        '/register', '/registercar', '/registerproduct',
        '/registercart', '/registerchat', '/registerreminder',
        '/addchat', '/checkout',
    ];
    app.use(WRITE_PATHS, writeLimiter);
}

app.use("/", UserRoute);
app.use("/", carRoute);
app.use("/", reminderRoute);
app.use("/", chatRoute);
app.use("/", productRoute);
app.use("/", cartRoute);

// Centralised error handler. Without this, body-parser's JSON-parse failures
// surface as `unhandledRejection`, which on Node 25 terminates the process
// — i.e. one bad request takes the whole API down. This converts them into a
// 400 response and leaves the server running.
app.use((err, req, res, _next) => {
    if (err && err.type === 'entity.parse.failed') {
        return res
            .status(400)
            .json({ status: false, message: 'invalid JSON in request body' });
    }
    console.error('Unhandled error in route:', err);
    res.status(500).json({ status: false, message: 'internal error' });
});

module.exports = app;
