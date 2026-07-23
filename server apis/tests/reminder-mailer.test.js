'use strict';
// Locks the date / recurrence maths behind the reminder-due emails.
// Pure functions only — no DB, no SMTP.

const { _internals } = require('../services/reminder-mailer');
const { parseYmd, toYmd, addDays, freqDays, nextOccurrence, buildMessage } =
    _internals;

const DAY = 24 * 60 * 60 * 1000;

describe('parseYmd', () => {
    test('parses the date-only format the Flutter picker writes', () => {
        expect(toYmd(parseYmd('2026-07-21'))).toBe('2026-07-21');
    });

    test('tolerates a full ISO timestamp on hand-made rows', () => {
        expect(toYmd(parseYmd('2026-07-21T13:45:00.000Z'))).toBe('2026-07-21');
    });

    test('returns null for junk rather than an Invalid Date', () => {
        for (const bad of ['', 'tomorrow', '21-07-2026', null, undefined, 42]) {
            expect(parseYmd(bad)).toBeNull();
        }
    });
});

describe('freqDays', () => {
    test('reads a positive day count', () => {
        expect(freqDays('90')).toBe(90);
        expect(freqDays('1')).toBe(1);
    });

    test('treats empty / zero / negative / junk as one-shot', () => {
        for (const v of ['', '0', '-5', 'abc', null, undefined]) {
            expect(freqDays(v)).toBe(0);
        }
    });
});

describe('nextOccurrence', () => {
    test('advances one period when the reminder is only just due', () => {
        const due = parseYmd('2026-07-21');
        const today = parseYmd('2026-07-21');
        expect(toYmd(nextOccurrence(due, 30, today))).toBe('2026-08-20');
    });

    test('skips past every missed occurrence instead of landing in the past', () => {
        // A reminder last due in January, swept in July: the result must be in
        // the future, otherwise the sweep would re-fire it on every tick.
        const due = parseYmd('2026-01-01');
        const today = parseYmd('2026-07-21');
        const next = nextOccurrence(due, 30, today);
        expect(next.getTime()).toBeGreaterThan(today.getTime());
        // and it must stay on the original cadence
        expect((next.getTime() - due.getTime()) % (30 * DAY)).toBe(0);
    });

    test('a daily reminder still lands in the future', () => {
        const due = parseYmd('2025-01-01');
        const today = parseYmd('2026-07-21');
        const next = nextOccurrence(due, 1, today);
        expect(next.getTime()).toBeGreaterThan(today.getTime());
    });
});

describe('addDays', () => {
    test('crosses a month boundary correctly', () => {
        expect(toYmd(addDays(parseYmd('2026-01-31'), 1))).toBe('2026-02-01');
    });

    test('handles a leap day', () => {
        expect(toYmd(addDays(parseYmd('2028-02-28'), 1))).toBe('2028-02-29');
    });
});

describe('buildMessage', () => {
    const rem = { title: 'Oil change', des: 'Use 5W-40 synthetic' };

    test('states the due date and the description', () => {
        const m = buildMessage(rem, { name: 'Bilal', dueYmd: '2026-07-21', nextYmd: null });
        expect(m.subject).toContain('Oil change');
        expect(m.text).toContain('2026-07-21');
        expect(m.text).toContain('Use 5W-40 synthetic');
        expect(m.text).toContain('Bilal');
    });

    test('mentions the next occurrence only when recurring', () => {
        const once = buildMessage(rem, { dueYmd: '2026-07-21', nextYmd: null });
        expect(once.text).not.toMatch(/repeats/i);

        const repeat = buildMessage(rem, { dueYmd: '2026-07-21', nextYmd: '2026-10-19' });
        expect(repeat.text).toMatch(/repeats/i);
        expect(repeat.text).toContain('2026-10-19');
    });

    test('escapes HTML so a title cannot inject markup into the email', () => {
        const evil = { title: '<script>alert(1)</script>', des: '' };
        const m = buildMessage(evil, { dueYmd: '2026-07-21', nextYmd: null });
        expect(m.html).not.toContain('<script>');
        expect(m.html).toContain('&lt;script&gt;');
    });

    test('works when the user has no name stored', () => {
        const m = buildMessage(rem, { name: '', dueYmd: '2026-07-21', nextYmd: null });
        expect(m.text.startsWith('Hi,')).toBe(true);
    });
});
