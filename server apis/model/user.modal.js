// User profile, keyed by Firebase UID.
// Passwords / email verification are handled by Firebase Auth — never here.
const mongoose = require('mongoose');
const db = require('../config/db');

const { Schema } = mongoose;

const userSchema = new Schema({
    firebaseUid: {
        type: String,
        required: true,
        unique: true,
        index: true,
    },
    email: {
        type: String,
        required: true,
        lowercase: true,
        index: true,
    },
    name: {
        type: String,
    },
    number: {
        type: String,
    },
    img: {
        type: String,
    },
    type: {
        type: String,
        // Stored verbatim from the client. Routing logic only branches on
        // "Seller Type" vs everything-else, so we don't want a hard enum
        // here — that would turn a frontend label drift into a 500.
        default: 'Buyer Type',
    },
}, { timestamps: true });

// Hide the Mongo internals from JSON responses.
userSchema.method('toSafeJSON', function () {
    const u = this.toObject();
    delete u.__v;
    return u;
});

const UserModel = db.model('user', userSchema);
module.exports = UserModel;
