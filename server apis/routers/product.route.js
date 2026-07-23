const app = require('express').Router();
const productmodel = require('../model/product.modal');
const { requireAuth } = require('../middleware/auth');

function canMutate(doc, user) {
    return !!doc && (doc.uid === user.uid || user.admin === true);
}

app.post('/registerproduct', requireAuth({ requireRole: 'Seller Type' }), async (req, res) => {
    try {
        const { title, des, img, price } = req.body;
        const created = new productmodel({
            title,
            des,
            img,
            price,
            status: 'false',
            uid: req.user.uid,
        });
        await created.save();
        res.json({ status: true, message: 'product registered Successfully' });
    } catch (e) {
        console.error('registerproduct:', e);
        res.status(500)
            .json({ status: false, message: 'registerproduct failed' });
    }
});

// Optional body filters: same shape as /allcar.
//   uid, status, page, limit. Empty body returns the first 100 products.
app.post('/allproduct', requireAuth(), async (req, res) => {
    try {
        const { uid, status } = req.body || {};
        const query = {};
        if (typeof uid === 'string' && uid)       query.uid = uid;
        if (typeof status === 'string' && status) query.status = status;

        const limit = Math.min(Math.max(parseInt(req.body?.limit, 10) || 100, 1), 200);
        const page = Math.max(parseInt(req.body?.page, 10) || 1, 1);
        const skip = (page - 1) * limit;

        const [data, total] = await Promise.all([
            productmodel.find(query).skip(skip).limit(limit),
            productmodel.countDocuments(query),
        ]);
        res.status(200).json({ data, page, limit, total });
    } catch (e) {
        console.error('allproduct:', e);
        res.json({ data: [], page: 1, limit: 100, total: 0 });
    }
});

app.post('/statuschangeproduct', requireAuth(), async (req, res) => {
    try {
        const { id, status } = req.body;
        const p = await productmodel.findById(id);
        if (!canMutate(p, req.user)) {
            return res
                .status(403)
                .json({ status: false, message: 'not your product' });
        }
        await productmodel.findByIdAndUpdate(id, { $set: { status } });
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('statuschangeproduct:', e);
        res.json({ status: false });
    }
});

app.post('/deleteproduct', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const p = await productmodel.findById(id);
        if (!canMutate(p, req.user)) {
            return res
                .status(403)
                .json({ status: false, message: 'not your product' });
        }
        await productmodel.findByIdAndDelete(id);
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('deleteproduct:', e);
        res.json({ status: false });
    }
});

app.post('/findoneproduct', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const p = await productmodel.findById(id);
        res.status(200).json({ data: p });
    } catch (e) {
        console.error('findoneproduct:', e);
        res.json({ status: false, message: 'findoneproduct failed' });
    }
});

module.exports = app;
