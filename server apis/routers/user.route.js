const app = require('express').Router();
const usermodel = require('../model/user.modal');
const { requireAuth, ADMIN_EMAILS } = require('../middleware/auth');

// Whitelist of self-assignable user types. Admin authority is granted by the
// env-driven `ADMIN_EMAILS` allowlist (or a Firebase custom claim), never by
// what the client puts in the request body — so 'admin' is deliberately
// excluded here. Anyone who sends an unknown value gets it normalized to
// 'Buyer Type' so the FE's `isAdmin = type == 'admin'` branch can never be
// reached by self-promotion.
const ALLOWED_TYPES = new Set(['Buyer Type', 'Seller Type']);
function safeType(raw) {
    if (typeof raw === 'string' && ALLOWED_TYPES.has(raw)) return raw;
    return undefined;
}

// POST /register
// Creates the Mongo profile for the *currently signed-in* Firebase user.
// The client must already have signed in with Firebase and send the ID
// token in `Authorization: Bearer <token>`. We extract uid + email from the
// token — never from the body — so a malicious client can't claim to be
// someone else.
app.post('/register', requireAuth(), async (req, res) => {
    try {
        const { uid: firebaseUid, email } = req.user;
        const { name, number, img } = req.body;
        const type = safeType(req.body.type);

        // Number must be unique across users, but the caller may legitimately
        // re-register with their own number — exclude their own row from the
        // clash check so /register stays idempotent for the same caller.
        if (number) {
            const numberClash = await usermodel.findOne({
                number,
                firebaseUid: { $ne: firebaseUid },
            });
            if (numberClash) {
                return res
                    .status(409)
                    .json({ status: false, message: 'Number already in use' });
            }
        }

        const existing = await usermodel.findOne({ firebaseUid });
        if (existing) {
            // /register is idempotent for the caller's own profile: any
            // mutable display field supplied overwrites the stored value.
            // This lets the seeder rewrite placeholders that /me's
            // first-admin-sign-in auto-create might have written
            // (e.g. name: 'Admin' → name: 'Umar').
            const updates = {};
            if (typeof name   === 'string' && name)   updates.name   = name;
            if (typeof number === 'string' && number) updates.number = number;
            if (typeof img    === 'string' && img)    updates.img    = img;
            if (type)                                 updates.type   = type;
            if (Object.keys(updates).length) {
                Object.assign(existing, updates);
                await existing.save();
            }
            return res.status(200).json({
                status: true,
                message: Object.keys(updates).length
                    ? 'Profile updated'
                    : 'profile already exists',
                data: existing.toSafeJSON(),
            });
        }

        const u = await new usermodel({
            firebaseUid,
            email,
            name,
            number,
            img,
            type: type || 'Buyer Type', // already whitelisted; falls back to Buyer
        }).save();
        res.status(201)
            .json({ status: true, message: 'Profile created', data: u.toSafeJSON() });
    } catch (e) {
        console.error('register error:', e);
        res.status(500).json({ status: false, message: 'register failed' });
    }
});

// GET /me — returns the current user's profile (creates one if missing so the
// client can recover from a half-finished signup without re-running it).
app.get('/me', requireAuth(), async (req, res) => {
    try {
        const { uid: firebaseUid, email, admin } = req.user;
        let u = await usermodel.findOne({ firebaseUid });
        if (!u && email) {
            // No row for this uid, but one may exist for the same email from
            // BEFORE this Firebase account was deleted and recreated (a new
            // account gets a new uid; the old Mongo profile is not removed).
            // Re-key that row instead of inserting a duplicate: two profiles
            // sharing an email is what breaks email-based lookups like the
            // support-chat admin resolution. Firebase enforces one account per
            // email, so the same address is the same person.
            const stale = await usermodel.findOne({ email }).sort({ updatedAt: -1 });
            if (stale) {
                stale.firebaseUid = firebaseUid;
                await stale.save();
                u = stale;
                console.log(`me: re-keyed profile for ${email} to uid ${firebaseUid}`);
            }
        }
        if (!u) {
            // Auto-create a minimal profile for ANY authenticated user that has
            // none yet. This recovers "half-registered" accounts — a Firebase
            // user exists but the Mongo profile was never created (signup
            // half-failed) or was later removed (admin deleted the user, which
            // does NOT delete the Firebase auth record). Without this, such a
            // user is deadlocked: signup says "email already in use" and login
            // says "profile not found". Type stays 'Buyer Type'; admin
            // authority is still decided by ADMIN_EMAILS, not this field.
            const fallbackName = admin
                ? 'Admin'
                : (typeof email === 'string' && email.includes('@')
                    ? email.split('@')[0]
                    : 'User');
            u = await new usermodel({
                firebaseUid,
                email,
                name: fallbackName,
                type: 'Buyer Type',
            }).save();
        }
        res.status(200).json({
            status: true,
            data: { ...u.toSafeJSON(), admin },
        });
    } catch (e) {
        console.error('me error:', e);
        res.status(500).json({ status: false, message: 'me failed' });
    }
});

// POST /findone — used by chat & detail views to display the other party's
// name / number / photo. Looks up by either firebaseUid (preferred) or email
// (legacy fallback so we don't have to rename every chat record at once).
app.post('/findone', requireAuth(), async (req, res) => {
    try {
        const { uid, email } = req.body;
        const query = uid ? { firebaseUid: uid } : email ? { email } : null;
        if (!query) {
            return res.status(400)
                .json({ status: false, message: 'uid or email required' });
        }
        // `email` is NOT unique in the schema, and a Firebase account that gets
        // deleted and recreated leaves its old profile behind while /me adds a
        // second one under the new uid. An unsorted findOne then returns the
        // DEAD row, so callers (support chat resolves the admin by email) key
        // their chat to a uid nobody authenticates as and the messages are
        // never delivered. Prefer the most recently active profile — the live
        // account is the one that has signed in since.
        const u = await usermodel.findOne(query).sort({ updatedAt: -1 });
        res.status(200).json({ data: u ? u.toSafeJSON() : null });
    } catch (e) {
        console.error('findone error:', e);
        res.status(500).json({ status: false, message: 'findone failed' });
    }
});

// Admin-only. Returns the managed-users list for the admin console.
// Admin accounts themselves are EXCLUDED: an admin is not a "user" to be
// listed/deleted here, and showing the signed-in admin their own row invites
// self-deletion (which orphans their Firebase auth record). Admin identity is
// the same env-driven allowlist the auth middleware uses, so this stays in one
// source of truth.
app.post('/allusers', requireAuth({ requireAdmin: true }), async (req, res) => {
    try {
        const users = await usermodel.find();
        const visible = users.filter(
            u => !ADMIN_EMAILS.has((u.email || '').toLowerCase()));
        res.status(200).json({ data: visible.map(u => u.toSafeJSON()) });
    } catch (e) {
        console.error('allusers error:', e);
        res.status(500).json({ status: false, message: 'allusers failed' });
    }
});

app.post('/deleteusers', requireAuth({ requireAdmin: true }), async (req, res) => {
    try {
        const { id } = req.body;
        await usermodel.findByIdAndDelete(id);
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('deleteusers error:', e);
        res.status(500).json({ status: false, message: 'deleteusers failed' });
    }
});

module.exports = app;
