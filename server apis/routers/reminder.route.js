const app = require('express').Router();
const remindermodel = require('../model/reminder.modal');
const { requireAuth } = require('../middleware/auth');

function canMutate(doc, user) {
    return !!doc && (doc.uid === user.uid || user.admin === true);
}

app.post('/registerreminder', requireAuth(), async (req, res) => {
    try {
        const { title, des, date, freq } = req.body;
        const created = new remindermodel({
            title, des, date, freq,
            uid: req.user.uid,
        });
        await created.save();
        res.json({ status: true, message: 'reminder registered Successfully' });
    } catch (e) {
        console.error('registerreminder:', e);
        res.status(500)
            .json({ status: false, message: 'registerreminder failed' });
    }
});

// Returns the caller's reminders (admins can request anyone's by passing uid).
app.post('/allreminder', requireAuth(), async (req, res) => {
    try {
        const requested = req.body && req.body.uid;
        const uid = req.user.admin && requested ? requested : req.user.uid;
        const reminders = await remindermodel.find({ uid });
        res.status(200).json({ data: reminders });
    } catch (e) {
        console.error('allreminder:', e);
        res.json({ data: [] });
    }
});

app.post('/updateremdate', requireAuth(), async (req, res) => {
    try {
        const { id, date } = req.body;
        const r = await remindermodel.findById(id);
        if (!canMutate(r, req.user)) {
            return res.status(403)
                .json({ status: false, message: 'not your reminder' });
        }
        await remindermodel.findByIdAndUpdate(id, { $set: { date } });
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('updateremdate:', e);
        res.json({ data: [] });
    }
});

app.post('/deletereminder', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const r = await remindermodel.findById(id);
        if (!canMutate(r, req.user)) {
            return res.status(403)
                .json({ status: false, message: 'not your reminder' });
        }
        await remindermodel.findByIdAndDelete(id);
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('deletereminder:', e);
        res.json({ status: false });
    }
});

module.exports = app;
