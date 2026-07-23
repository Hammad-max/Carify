// Firebase ID-token verification middleware.
//
// Verifies the JWT cryptographically against Firebase's public JWKS, so we
// never need a service-account private key on this server. Tokens are
// signed by Firebase Auth at sign-in time; we extract the user's Firebase
// UID and email and attach them to `req.user` for downstream handlers.
//
// Admin role is decided by an env-driven allow-list of emails
// (ADMIN_EMAILS, comma-separated). For production this should be a Firebase
// custom claim set via the Admin SDK, but the env approach keeps the
// service-account-less model.

const { jwtVerify, createRemoteJWKSet } = require('jose');

const PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'carify-1a63a';
const ISSUER = `https://securetoken.google.com/${PROJECT_ID}`;
const JWKS = createRemoteJWKSet(
    new URL(
        'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));
// Built-in admin allowlist. `admin@carify.com` is the hardcoded demo admin
// (its Firebase Auth account is created out-of-band; see the login viewmodel's
// `_kAdminBypassEmail` which lets that one address skip the verification gate).
// `admin@admin.com` is the legacy default kept for back-compat. Override the
// whole list with `ADMIN_EMAILS=a@x.com,b@x.com` in production.
const ADMIN_EMAILS = new Set(
    (process.env.ADMIN_EMAILS || 'admin@carify.com,admin@admin.com')
        .split(',')
        .map(e => e.trim().toLowerCase())
        .filter(Boolean));

async function verifyFirebaseToken(token) {
    const { payload } = await jwtVerify(token, JWKS, {
        issuer: ISSUER,
        audience: PROJECT_ID,
    });
    return payload;
}

// Express middleware. Pass `{ requireAdmin: true }` for admin-only routes,
// or `{ requireRole: 'Seller Type' }` to require a specific stored profile
// type. Role lookup falls through to `usermodel` so the gate uses the
// authoritative server-side value, not anything the client could spoof.
function requireAuth({ requireAdmin = false, requireRole } = {}) {
    return async (req, res, next) => {
        try {
            const header = req.headers.authorization || '';
            if (!header.startsWith('Bearer ')) {
                return res
                    .status(401)
                    .json({ status: false, message: 'Missing Bearer token' });
            }
            const token = header.slice(7);
            const payload = await verifyFirebaseToken(token);
            const email = (payload.email || '').toLowerCase();
            req.user = {
                uid: payload.user_id || payload.sub,
                email,
                emailVerified: !!payload.email_verified,
                admin: ADMIN_EMAILS.has(email) || payload.admin === true,
            };
            if (requireAdmin && !req.user.admin) {
                return res
                    .status(403)
                    .json({ status: false, message: 'Admin only' });
            }
            if (requireRole && !req.user.admin) {
                // Admins bypass role gates. Everyone else must have the
                // matching `type` in their Mongo profile.
                const usermodel = require('../model/user.modal');
                const u = await usermodel.findOne({
                    firebaseUid: req.user.uid,
                });
                if (!u || u.type !== requireRole) {
                    return res
                        .status(403)
                        .json({
                            status: false,
                            message: `${requireRole} only`,
                        });
                }
            }
            next();
        } catch (e) {
            return res
                .status(401)
                .json({ status: false, message: `Invalid token: ${e.message}` });
        }
    };
}

module.exports = { requireAuth, verifyFirebaseToken, ADMIN_EMAILS };
