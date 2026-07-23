// Auth-middleware behaviour. These tests do NOT need a real Mongo or a real
// Firebase project — they verify the contract: missing/garbage tokens get
// 401, well-formed-but-unverifiable tokens get 401, and the `requireRole`
// gate returns 403 when the caller isn't admin.

const express = require('express');
const request = require('supertest');

// Stub the auth middleware's JWKS verifier so the test never reaches out
// to Google. Anything that returns a payload counts as "valid".
jest.mock('jose', () => ({
    jwtVerify: jest.fn(async (token) => {
        if (token === 'good-buyer') {
            return { payload: { user_id: 'buyer-uid', email: 'b@x.com' } };
        }
        if (token === 'good-admin') {
            return { payload: { user_id: 'admin-uid', email: 'admin@admin.com' } };
        }
        throw new Error('bad token');
    }),
    createRemoteJWKSet: jest.fn(() => ({})),
}));

// Stub the user model so requireRole's lookup doesn't need Mongo.
jest.mock('../model/user.modal', () => ({
    findOne: jest.fn(async ({ firebaseUid }) => {
        if (firebaseUid === 'buyer-uid') return { type: 'Buyer Type' };
        if (firebaseUid === 'seller-uid') return { type: 'Seller Type' };
        return null;
    }),
}));

const { requireAuth } = require('../middleware/auth');

function buildApp(mw) {
    const app = express();
    app.get('/check', mw, (_req, res) => res.json({ ok: true }));
    return app;
}

describe('requireAuth', () => {
    test('missing Authorization → 401', async () => {
        const res = await request(buildApp(requireAuth())).get('/check');
        expect(res.status).toBe(401);
        expect(res.body.message).toMatch(/Missing Bearer/);
    });

    test('non-Bearer scheme → 401', async () => {
        const res = await request(buildApp(requireAuth()))
            .get('/check')
            .set('Authorization', 'Basic dXNlcjpwYXNz');
        expect(res.status).toBe(401);
    });

    test('bogus token → 401', async () => {
        const res = await request(buildApp(requireAuth()))
            .get('/check')
            .set('Authorization', 'Bearer bogus');
        expect(res.status).toBe(401);
        expect(res.body.message).toMatch(/Invalid token/);
    });

    test('valid buyer token → 200', async () => {
        const res = await request(buildApp(requireAuth()))
            .get('/check')
            .set('Authorization', 'Bearer good-buyer');
        expect(res.status).toBe(200);
        expect(res.body).toEqual({ ok: true });
    });

    test('requireAdmin blocks non-admin → 403', async () => {
        const res = await request(buildApp(requireAuth({ requireAdmin: true })))
            .get('/check')
            .set('Authorization', 'Bearer good-buyer');
        expect(res.status).toBe(403);
        expect(res.body.message).toMatch(/Admin only/);
    });

    test('requireAdmin lets admin through → 200', async () => {
        // admin@admin.com is in the default ADMIN_EMAILS set.
        const res = await request(buildApp(requireAuth({ requireAdmin: true })))
            .get('/check')
            .set('Authorization', 'Bearer good-admin');
        expect(res.status).toBe(200);
    });

    test('requireRole=Seller blocks Buyer → 403', async () => {
        const res = await request(
            buildApp(requireAuth({ requireRole: 'Seller Type' })))
            .get('/check')
            .set('Authorization', 'Bearer good-buyer');
        expect(res.status).toBe(403);
        expect(res.body.message).toMatch(/Seller Type only/);
    });

    test('requireRole lets matching role through', async () => {
        // Re-mock the user model so this caller is a Seller.
        const user = require('../model/user.modal');
        user.findOne.mockImplementationOnce(async () => ({ type: 'Seller Type' }));

        const res = await request(
            buildApp(requireAuth({ requireRole: 'Seller Type' })))
            .get('/check')
            .set('Authorization', 'Bearer good-buyer');
        expect(res.status).toBe(200);
    });
});
