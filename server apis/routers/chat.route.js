const chat = require('../model/chat.modal');
const { requireAuth } = require('../middleware/auth');
const app = require('express').Router();

// Create or reuse a 1:1 chat between the caller (uid) and `did`.
// Caller is always pulled from the auth token — never from the body.
app.post('/registerchat', requireAuth(), async (req, res) => {
    try {
        const uid = req.user.uid;
        const { did } = req.body;
        if (!did) {
            return res.status(400)
                .json({ status: false, message: 'did required' });
        }
        // A 1:1 chat is UNORDERED — {me, them} and {them, me} are the same
        // conversation. Matching only { uid, did } meant the second person to
        // open the thread missed the existing row and created a duplicate, so
        // each side then wrote into its own copy and neither ever saw the
        // other's messages. Match both orientations, exactly as /allchatbydid
        // below already does.
        const existing = await chat.findOne({
            $or: [{ uid, did }, { uid: did, did: uid }],
        });
        if (existing) {
            return res.status(200).json({
                status: true,
                message: existing._id,
                did: existing.did,
            });
        }
        const created = new chat({
            uid,
            did,
            c: [],
            date: new Date().toISOString(),
        });
        await created.save();
        res.status(200).json({
            status: true,
            message: created._id,
            did: created.did,
        });
    } catch (error) {
        console.error('registerchat:', error);
        res.status(500).json({ status: false, message: '', did: '' });
    }
});

app.post('/allchatbyid', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const c = await chat.findById(id);
        if (!c) {
            return res.status(404).json({ status: false, data: null });
        }
        // Only the two parties (or an admin) can read this thread.
        if (c.uid !== req.user.uid && c.did !== req.user.uid && !req.user.admin) {
            return res.status(403).json({ status: false, message: 'forbidden' });
        }
        res.status(200).json({ status: true, data: c });
    } catch (error) {
        console.error('allchatbyid:', error);
        res.status(500).json({ status: false, data: [] });
    }
});

// Returns every chat the caller participates in (matched on either side).
app.post('/allchatbydid', requireAuth(), async (req, res) => {
    try {
        // Backwards compat: the field's name in the original API is `did`,
        // but we ignore the body here for safety — the caller IS the user.
        const me = req.user.uid;
        const chats = await chat.find({ $or: [{ uid: me }, { did: me }] });
        res.status(200).json({ status: true, data: chats });
    } catch (error) {
        console.error('allchatbydid:', error);
        res.status(500).json({ status: false, data: [] });
    }
});

app.post('/addchat', requireAuth(), async (req, res) => {
    try {
        const { id, data } = req.body;
        const c = await chat.findById(id);
        if (!c) {
            return res.status(404).json({ status: false });
        }
        // Only the two parties may post to this thread.
        if (c.uid !== req.user.uid && c.did !== req.user.uid) {
            return res.status(403).json({ status: false, message: 'forbidden' });
        }
        // Force sendby to be the caller so a participant can't impersonate.
        const safeData = {
            ...data,
            sendby: req.user.uid,
            date: data?.date || new Date().toISOString(),
        };
        c.c.push(safeData);
        await chat.findByIdAndUpdate(id, { $set: { c: c.c } });
        res.status(200).json({ status: true });
    } catch (error) {
        console.error('addchat:', error);
        res.status(500).json({ status: false });
    }
});

module.exports = app;
