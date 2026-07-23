// Mongoose connection.
// Uses the default mongoose connection (so any plugin that uses
// `mongoose.model(...)` sees the same data as our models).
const mongoose = require('mongoose');

mongoose.Promise = global.Promise;

async function init(uri) {
    await mongoose.connect(uri, {});
    console.log(`MongoDb connected: ${uri}`);
    return mongoose.connection;
}

// Re-export the default mongoose for models to register against. They can
// continue calling `db.model('user', schema)` and it routes through to
// mongoose.model on the default connection.
module.exports = mongoose;
module.exports.init = init;
