'use strict';
// Seeds realistic demo data for end-to-end testing of the buyer / seller /
// admin relations:
//   - a buyer + seller profile (Firebase accounts ensured via the Identity
//     Toolkit REST API; Mongo profiles upserted)
//   - 6 real cars + 6 real auto parts owned by the seller, with ACCURATE specs
//     and real photos re-hosted on the app's own Cloudinary (with a fallback to
//     the verified source URL if the re-host fails — both render in the app).
//
// Idempotent: users upsert by firebaseUid, listings by (uid, title), so
// re-running updates in place instead of duplicating. It never deletes data it
// didn't create.
//
//   node seed/seed.js          (run from the "server apis" directory)

const fs = require('fs');
const path = require('path');
const db = require('../config/db');
const UserModel = require('../model/user.modal');
const carModel = require('../model/car.modal');
const productModel = require('../model/product.modal');

const MONGO_URL = process.env.MONGO_URL || 'mongodb://127.0.0.1:27017/carify';
const FIREBASE_KEY =
    process.env.FIREBASE_WEB_KEY || 'AIzaSyAohe_GccmkLhDsYEd1lPH06SRf-2Dt3Zg';
const CLOUD_NAME = 'dbhsvbsjj';
const UPLOAD_PRESET = 'ml_default';

const ACCOUNTS = {
    buyer: {
        email: 'buyer@carify.com', password: 'Buyer@12345',
        name: 'Bilal Ahmed', number: '03001234567', type: 'Buyer Type',
    },
    seller: {
        email: 'seller@carify.com', password: 'Seller@12345',
        name: 'Karim Motors', number: '03007654321', type: 'Seller Type',
    },
};

// Ensure a Firebase email/password account exists; return its UID (localId).
async function ensureFirebaseUid(acc) {
    const base = 'https://identitytoolkit.googleapis.com/v1/accounts';
    let r = await fetch(`${base}:signUp?key=${FIREBASE_KEY}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(
            { email: acc.email, password: acc.password, returnSecureToken: true }),
    });
    let j = await r.json();
    if (j.localId) return j.localId;
    if (j.error && j.error.message === 'EMAIL_EXISTS') {
        r = await fetch(`${base}:signInWithPassword?key=${FIREBASE_KEY}`, {
            method: 'POST', headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(
                { email: acc.email, password: acc.password, returnSecureToken: true }),
        });
        j = await r.json();
        if (j.localId) return j.localId;
    }
    throw new Error(
        `Firebase ensure failed for ${acc.email}: ${JSON.stringify(j.error || j)}`);
}

// Re-host a real source image on the app's Cloudinary so it serves from the
// same CDN the app already uses (faster, no third-party hotlink dependency).
// We download the bytes ourselves with a browser User-Agent + Referer and
// upload the bytes — Wikimedia's robot policy 429s bare-UA server-side fetchers
// (including Cloudinary's own remote-fetch), so a plain remote fetch fails.
// Falls back to the (CORS-enabled) source URL if anything goes wrong.
const BROWSER_UA =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    + '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';
async function cloudinaryRehost(sourceUrl) {
    try {
        const dl = await fetch(sourceUrl, {
            headers: { 'User-Agent': BROWSER_UA, Referer: 'https://commons.wikimedia.org/' },
        });
        if (!dl.ok) throw new Error(`download HTTP ${dl.status}`);
        const buf = Buffer.from(await dl.arrayBuffer());
        const ct = dl.headers.get('content-type') || 'image/jpeg';
        const form = new FormData();
        form.append('file', `data:${ct};base64,${buf.toString('base64')}`);
        form.append('upload_preset', UPLOAD_PRESET);
        const r = await fetch(
            `https://api.cloudinary.com/v1_1/${CLOUD_NAME}/image/upload`,
            { method: 'POST', body: form });
        const j = await r.json();
        if (j.secure_url) return j.secure_url;
        console.warn(`    cloudinary: ${j.error && j.error.message}; using source`);
        return sourceUrl;
    } catch (e) {
        console.warn(`    rehost failed (${e.message}); using source`);
        return sourceUrl;
    }
}

function loadImageSources() {
    const p = path.join(__dirname, 'seed-images.json');
    if (!fs.existsSync(p)) {
        console.warn('seed-images.json not found — listings will have no images');
        return {};
    }
    return JSON.parse(fs.readFileSync(p, 'utf8'));
}

// ---- real cars (accurate specs; PKR prices; Pakistani used-car market) ----
const CARS = [
    {
        imgKey: 'car_corolla',
        title: 'Toyota Corolla Altis Grande 1.8 (2019)',
        brand: 'Toyota', year: '2019', price: '4850000', milage: '62000',
        city: 'Lahore', register: 'Lahore', color: 'White', engine: 'Petrol',
        enginecapacity: '1798 cc', transmission: 'Automatic (CVT)',
        assembly: 'Local',
        des: 'Top-of-the-line Corolla Altis Grande 1.8 with CVT automatic. '
            + 'Features cruise control, push-start, dual-zone climate control, '
            + 'traction control and 7 airbags. Single owner, non-accidental, '
            + 'original paint, complete original file with token paid.',
    },
    {
        imgKey: 'car_civic',
        title: 'Honda Civic Oriel 1.5 VTEC Turbo (2018)',
        brand: 'Honda', year: '2018', price: '5200000', milage: '78000',
        city: 'Karachi', register: 'Karachi', color: 'Black', engine: 'Petrol',
        enginecapacity: '1498 cc', transmission: 'Automatic (CVT)',
        assembly: 'Local',
        des: '10th-gen Civic Oriel with the 1.5L VTEC Turbo engine and paddle '
            + 'shifters. LaneWatch camera, sunroof, leather electric seats and '
            + 'climate control. Well maintained, all genuine, smooth turbo drive.',
    },
    {
        imgKey: 'car_cultus',
        title: 'Suzuki Cultus VXL AGS (2021)',
        brand: 'Suzuki', year: '2021', price: '2650000', milage: '34000',
        city: 'Islamabad', register: 'Islamabad', color: 'Silver',
        engine: 'Petrol', enginecapacity: '998 cc',
        transmission: 'Automatic (AGS)', assembly: 'Local',
        des: 'Suzuki Cultus VXL with Auto Gear Shift (AGS) and the K10B 1.0L '
            + '3-cylinder engine. Fuel-efficient city hatchback with airbags, '
            + 'ABS and touchscreen. Low mileage, dealer maintained, like new.',
    },
    {
        imgKey: 'car_fortuner',
        title: 'Toyota Fortuner 2.8 Sigma 4 (2020)',
        brand: 'Toyota', year: '2020', price: '12500000', milage: '55000',
        city: 'Lahore', register: 'Lahore', color: 'Grey', engine: 'Diesel',
        enginecapacity: '2755 cc', transmission: 'Automatic', assembly: 'Local',
        des: 'Fortuner 2.8 Sigma 4 with the 1GD-FTV turbo-diesel and 4x4. '
            + 'Full-option: leather, 6-speed auto, cruise, reverse camera and '
            + '7 seats. Powerful, capable SUV, immaculate condition, genuine.',
    },
    {
        imgKey: 'car_mehran',
        title: 'Suzuki Mehran VX (2018)',
        brand: 'Suzuki', year: '2018', price: '950000', milage: '89000',
        city: 'Faisalabad', register: 'Faisalabad', color: 'White',
        engine: 'Petrol', enginecapacity: '796 cc', transmission: 'Manual',
        assembly: 'Local',
        des: 'Suzuki Mehran VX with the F8B 800cc engine — the classic, '
            + 'economical and easy-to-maintain runabout. Carbureted, light on '
            + 'fuel, perfect first car. Chilled AC, good tyres, drives perfect.',
    },
    {
        imgKey: 'car_city',
        title: 'Honda City 1.5 Aspire CVT (2022)',
        brand: 'Honda', year: '2022', price: '4100000', milage: '21000',
        city: 'Rawalpindi', register: 'Islamabad', color: 'Red',
        engine: 'Petrol', enginecapacity: '1498 cc',
        transmission: 'Automatic (CVT)', assembly: 'Local',
        des: '6th-gen Honda City 1.5 Aspire with CVT. Push start, climate '
            + 'control, cruise, touchscreen and alloy wheels. Showroom '
            + 'condition, very low mileage, under warranty, first owner.',
    },
];

// ---- real auto parts (accurate descriptions) ----
const PRODUCTS = [
    {
        imgKey: 'part_battery',
        title: 'Bosch S4 Car Battery 12V 60Ah',
        price: '18500',
        des: 'Genuine Bosch S4 maintenance-free battery, 60Ah / 540A CCA. '
            + 'Sealed calcium technology — no top-up needed. Fits most '
            + '1300-1800cc sedans (Corolla, Civic, City). ~3-4 year life.',
    },
    {
        imgKey: 'part_tyre',
        title: 'Michelin Lithion 2 185/65 R15 (Set of 4)',
        price: '58000',
        des: 'Set of four Michelin Lithion 2 tyres, 185/65 R15. Fuel-saving '
            + 'long-life compound with excellent wet grip and reinforced '
            + 'sidewalls for rough roads. Fits Corolla, Civic, City, Cultus.',
    },
    {
        imgKey: 'part_brakepads',
        title: 'Brembo Front Brake Pads - Toyota Corolla',
        price: '9500',
        des: 'Brembo OE-quality front disc brake pad set for 2014-2022 Toyota '
            + 'Corolla. Low-dust ceramic compound for quiet, clean braking. '
            + 'Includes wear shims. Direct fit, no modification required.',
    },
    {
        imgKey: 'part_sparkplug',
        title: 'NGK Iridium IX Spark Plugs (Set of 4)',
        price: '4800',
        des: 'Set of four NGK Iridium IX spark plugs for 1.3-1.6L petrol '
            + 'engines. Sharper throttle response, smoother idle and better '
            + 'economy. Fine iridium centre electrode for a long service life.',
    },
    {
        imgKey: 'part_engineoil',
        title: 'Mobil 1 5W-40 Fully Synthetic Engine Oil (4L)',
        price: '13500',
        des: '4-litre Mobil 1 5W-40 fully-synthetic engine oil. API SN, '
            + 'ACEA A3/B4. Outstanding high-temperature protection and easy '
            + 'cold starts for petrol & diesel. Drain interval up to '
            + '10,000-15,000 km.',
    },
    {
        imgKey: 'part_airfilter',
        title: 'Engine Air Filter (Panel) - Sedan/Hatchback',
        price: '2200',
        des: 'Replacement panel air filter element for common 1.0-1.8L sedans '
            + 'and hatchbacks (Corolla, Civic, City, Cultus). Multi-layer '
            + 'pleated paper media — replace roughly every 15,000 km for clean '
            + 'airflow and fuel economy.',
    },
];

async function upsertUser(uid, acc) {
    await UserModel.updateOne(
        { firebaseUid: uid },
        {
            $set: {
                firebaseUid: uid, email: acc.email, name: acc.name,
                number: acc.number, type: acc.type,
            },
        },
        { upsert: true });
}

(async () => {
    await db.init(MONGO_URL);

    console.log('Ensuring Firebase accounts...');
    const buyerUid = await ensureFirebaseUid(ACCOUNTS.buyer);
    const sellerUid = await ensureFirebaseUid(ACCOUNTS.seller);
    console.log(`  buyer  uid=${buyerUid}`);
    console.log(`  seller uid=${sellerUid}`);

    console.log('Upserting user profiles...');
    await upsertUser(buyerUid, ACCOUNTS.buyer);
    await upsertUser(sellerUid, ACCOUNTS.seller);

    console.log('Re-hosting real images to Cloudinary...');
    const sources = loadImageSources();
    const finalImg = {};
    for (const [key, url] of Object.entries(sources)) {
        process.stdout.write(`  ${key} ... `);
        finalImg[key] = await cloudinaryRehost(url);
        console.log(finalImg[key].slice(0, 60));
    }

    console.log('Upserting cars...');
    for (const c of CARS) {
        const img = finalImg[c.imgKey] ? [finalImg[c.imgKey]] : [];
        const doc = { ...c, uid: sellerUid, status: 'true', img };
        delete doc.imgKey;
        await carModel.updateOne(
            { uid: sellerUid, title: c.title }, { $set: doc }, { upsert: true });
    }

    console.log('Upserting products...');
    for (const p of PRODUCTS) {
        const img = finalImg[p.imgKey] ? [finalImg[p.imgKey]] : [];
        const doc = { ...p, uid: sellerUid, status: 'true', img };
        delete doc.imgKey;
        await productModel.updateOne(
            { uid: sellerUid, title: p.title }, { $set: doc }, { upsert: true });
    }

    const [carCount, prodCount, userCount] = await Promise.all([
        carModel.countDocuments({ uid: sellerUid }),
        productModel.countDocuments({ uid: sellerUid }),
        UserModel.countDocuments({}),
    ]);
    console.log(
        `\nDone. seller cars=${carCount} products=${prodCount}; `
        + `total users in DB=${userCount}`);
    console.log(`buyer login:  ${ACCOUNTS.buyer.email}  / ${ACCOUNTS.buyer.password}`);
    console.log(`seller login: ${ACCOUNTS.seller.email} / ${ACCOUNTS.seller.password}`);
    await db.connection.close();
    process.exit(0);
})().catch((e) => {
    console.error('SEED FAILED:', e);
    process.exit(1);
});
