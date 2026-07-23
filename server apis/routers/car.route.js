const app = require('express').Router();
const carmodel = require('../model/car.modal');
const { requireAuth } = require('../middleware/auth');

// Helper: only the owner of the doc OR an admin may mutate it.
function canMutate(doc, user) {
    return !!doc && (doc.uid === user.uid || user.admin === true);
}

app.post('/registercar', requireAuth(), async (req, res) => {
    try {
        const {
            title, des, img, price, milage, city, year, brand, register,
            color, engine, enginecapacity, transmission, assemble, status,
        } = req.body;
        const created = new carmodel({
            title, des, img, price, milage, city, year, brand, register,
            color, engine, enginecapacity, transmission, assemble,
            status: status || 'false',
            uid: req.user.uid, // owner is always the caller — never body-supplied
        });
        await created.save();
        res.json({ status: true, message: 'car registered Successfully' });
    } catch (e) {
        console.error('registercar:', e);
        res.status(500)
            .json({ status: false, message: 'registercar failed' });
    }
});

// Optional body filters:
//   uid     — restrict to a specific seller's cars (use {uid: req.user.uid} from
//             the client to fetch the caller's own cars)
//   status  — 'true' (approved) / 'false' (pending) / 'sold' / 'reject'
//   brand   — case-insensitive substring match on `brand`
//   city    — case-insensitive substring match on `city`
//   page    — 1-based; defaults to 1
//   limit   — items per page; defaults to 100, capped at 200 to avoid
//             unbounded responses on a large dataset
// Backward compatible: an empty body returns the first 100 cars.
app.post('/allcar', requireAuth(), async (req, res) => {
    try {
        const { uid, status, brand, city } = req.body || {};
        const query = {};
        if (typeof uid === 'string' && uid)       query.uid = uid;
        if (typeof status === 'string' && status) query.status = status;
        if (typeof brand === 'string' && brand)   query.brand = new RegExp(brand, 'i');
        if (typeof city === 'string' && city)     query.city = new RegExp(city, 'i');

        const limit = Math.min(Math.max(parseInt(req.body?.limit, 10) || 100, 1), 200);
        const page = Math.max(parseInt(req.body?.page, 10) || 1, 1);
        const skip = (page - 1) * limit;

        const [data, total] = await Promise.all([
            carmodel.find(query).skip(skip).limit(limit),
            carmodel.countDocuments(query),
        ]);
        res.status(200).json({ data, page, limit, total });
    } catch (e) {
        console.error('allcar:', e);
        res.json({ data: [], page: 1, limit: 100, total: 0 });
    }
});

app.post('/statuschange', requireAuth(), async (req, res) => {
    try {
        const { id, status } = req.body;
        const car = await carmodel.findById(id);
        if (!canMutate(car, req.user)) {
            return res
                .status(403)
                .json({ status: false, message: 'not your car' });
        }
        await carmodel.findByIdAndUpdate(id, { $set: { status } });
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('statuschange:', e);
        res.json({ status: false });
    }
});

app.post('/deletecar', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const car = await carmodel.findById(id);
        if (!canMutate(car, req.user)) {
            return res
                .status(403)
                .json({ status: false, message: 'not your car' });
        }
        await carmodel.findByIdAndDelete(id);
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('deletecar:', e);
        res.json({ status: false });
    }
});

app.post('/findonecar', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const car = await carmodel.findById(id);
        res.status(200).json({ data: car });
    } catch (e) {
        console.error('findonecar:', e);
        res.json({ status: false, message: 'findonecar failed' });
    }
});

module.exports = app;
