// Drops the `deviceid` field on every user document — the FE no longer
// pushes FCM tokens to the backend now that the mobile-app build was
// removed (FE is web-only and uses the browser's own service worker for
// any push). Keeping the field around just bloats the row.
//
// Idempotent: `$unset` on a missing field is a no-op.
module.exports = async function up(db) {
    const res = await db.collection('users').updateMany(
        { deviceid: { $exists: true } },
        { $unset: { deviceid: '' } },
    );
    console.log(`  → unset deviceid on ${res.modifiedCount} user(s)`);
};
