const mongoose = require('mongoose');
const db = require('../config/db');

const { Schema } = mongoose;

const reminderSchema = new Schema({
    title: { type: String },
    des: { type: String },
    date: { type: String },
    uid: { type: String, index: true },
    freq: { type: String },
    // The due-date ('YYYY-MM-DD') we have already emailed the owner about.
    // `date` is date-only, so a due reminder stays due all day; without this
    // the mail sweep would re-send on every tick. Absent on legacy rows, which
    // simply means "never notified" — no migration needed.
    lastNotifiedFor: { type: String },
}, { timestamps: true });

const reminderModel = db.model('reminder', reminderSchema);
module.exports = reminderModel;
