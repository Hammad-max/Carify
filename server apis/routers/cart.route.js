const app = require('express').Router();
const cartmodel = require('../model/cart.modal');
const { requireAuth } = require('../middleware/auth');

function canMutate(doc, user) {
    return !!doc && (doc.uid === user.uid || user.admin === true);
}

app.post('/registercart', requireAuth(), async (req, res) => {
    try {
        const { pid, quantity, type } = req.body;
        const created = new cartmodel({
            uid: req.user.uid,
            pid,
            quantity,
            type,
            isbook: 'false',
        });
        await created.save();
        res.json({ status: true, message: 'cart registered Successfully' });
    } catch (e) {
        console.error('registercart:', e);
        res.status(500).json({ status: false, message: 'registercart failed' });
    }
});

// Returns only the caller's cart (admins see all).
app.post('/allcart', requireAuth(), async (req, res) => {
    try {
        const query = req.user.admin ? {} : { uid: req.user.uid };
        const carts = await cartmodel.find(query);
        res.status(200).json({ data: carts });
    } catch (e) {
        console.error('allcart:', e);
        res.json({ data: [] });
    }
});

app.post('/changecartproduct', requireAuth(), async (req, res) => {
    try {
        const { id, quantity } = req.body;
        const c = await cartmodel.findById(id);
        if (!canMutate(c, req.user)) {
            return res.status(403)
                .json({ status: false, message: 'not your cart item' });
        }
        await cartmodel.findByIdAndUpdate(id, { $set: { quantity } });
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('changecartproduct:', e);
        res.json({ status: false });
    }
});

app.post('/deletecart', requireAuth(), async (req, res) => {
    try {
        const { id } = req.body;
        const c = await cartmodel.findById(id);
        if (!canMutate(c, req.user)) {
            return res.status(403)
                .json({ status: false, message: 'not your cart item' });
        }
        await cartmodel.findByIdAndDelete(id);
        res.status(200).json({ status: true });
    } catch (e) {
        console.error('deletecart:', e);
        res.json({ status: false });
    }
});

// Checks out the caller's own cart. Server picks the uid — never the body.
app.post('/checkout', requireAuth(), async (req, res) => {
    try {
        const result = await cartmodel.updateMany(
            { uid: req.user.uid },
            { $set: { isbook: 'true' } });
        res.json({
            status: true,
            message: `Updated ${result.modifiedCount} cart item(s)`,
        });
    } catch (e) {
        console.error('checkout:', e);
        res.json({ status: false, message: 'checkout failed' });
    }
});

module.exports = app;
