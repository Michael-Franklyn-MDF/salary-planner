// Generates parity fixtures for the Flutter port from the TypeScript implementation.
// Run with: TZ=Africa/Nairobi npx vitest run src/__parity__
// Output: test/fixtures/parity/*.json (consumed by the Dart parity tests).
// Removed together with the rest of src/ when the React app is retired.
import { mkdirSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { it } from 'vitest'
import { calculateSummary } from '@/domain/calc'
import { dueItemsForRange } from '@/domain/calendar'
import { migrateState } from '@/domain/migrate'
import { allowance, configureCycle, evaluateAmount, nextPayday, payBill, rollover, type Frequency } from '@/domain/obol'
import type { AppState } from '@/domain/types'
import { formatLongDate, formatMoney, formatMonthYear, formatShortDate } from '@/lib/format'

const out = resolve(__dirname, '../../test/fixtures/parity')

function write(name: string, data: unknown) {
  mkdirSync(out, { recursive: true })
  writeFileSync(resolve(out, `${name}.json`), `${JSON.stringify(data, null, 2)}\n`)
}

function capture(run: () => unknown): unknown {
  try {
    return { ok: run() }
  } catch (error) {
    return { error: (error as Error).message }
  }
}

function baseState(): AppState {
  const state = migrateState(null)
  state.income = 120000.5
  state.recurring = [
    { id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: 1, note: '' },
    { id: 'gym', name: 'Gym', amount: 3500.25, dayOfMonth: 31, note: '' },
    { id: 'water', name: 'Water', amount: 800.1, dayOfMonth: 'last', note: '' },
    { id: 'nodate', name: 'Someday', amount: 999, dayOfMonth: null, note: 'whenever' },
    { id: 'leap', name: 'Leap', amount: 290, dayOfMonth: 29, note: '' },
  ]
  state.oneOffs = [
    { id: 'school', name: 'School fees', amount: 15000, date: '2026-02-14', note: '' },
    { id: 'undated', name: 'Undated', amount: 100, date: null, note: 'soon' },
  ]
  state.debts = [
    { id: 'loan', name: 'Loan', amount: 5000, dayOfMonth: 15, endDate: '2026-04-15', note: '' },
    { id: 'card', name: 'Card', amount: 2000.33, dayOfMonth: 30, endDate: null, note: '' },
  ]
  state.dailySpend = [
    { id: 's1', amount: 250.1, category: 'cat-food', date: '2026-02-01', note: 'Lunch' },
    { id: 's2', amount: 0.2, category: 'cat-transport', date: '2026-02-28', note: '' },
    { id: 's3', amount: 1200, category: 'cat-food', date: '2026-03-01', note: '' },
    { id: 's4', amount: 99.99, category: 'missing', date: '2025-12-31', note: '' },
  ]
  state.paidOccurrences = [{ kind: 'recurring', itemId: 'rent', date: '2026-03-01' }]
  return state
}

it('calc', () => {
  const state = baseState()
  const dates = ['2025-12-31', '2026-01-15', '2026-02-01', '2026-02-28', '2026-03-01', '2026-03-31']
  write('calc', {
    states: [{ name: 'base', state }, { name: 'empty', state: migrateState(null) }].map(({ name, state: s }) => ({
      name,
      state: s,
      results: dates.map((today) => ({ today, summary: calculateSummary(s, today) })),
    })),
  })
})

it('calendar', () => {
  const state = baseState()
  const ranges: Array<[string, string]> = [
    ['2026-01-01', '2026-12-31'],
    ['2028-02-01', '2028-03-01'],
    ['2026-03-10', '2026-03-01'],
    ['2026-02-30', '2026-03-05'],
  ]
  write('calendar', {
    state,
    ranges: ranges.map(([from, to]) => ({
      from,
      to,
      due: dueItemsForRange(state, from, to).map((x) => ({ kind: x.kind, id: x.item.id, date: x.date })),
    })),
  })
})

it('migrate', () => {
  const inputs: unknown[] = [
    null,
    [],
    'text',
    {},
    {
      income: 100000,
      exp: [{ name: 'Rent', amount: 30000, due: '5th' }, { name: 'Last', amount: 1, due: 'end of month' }, { name: 'Bad', amount: 'x', due: 'when I can' }, { amount: Infinity, due: '32' }],
      oneoff: [{ name: 'School', amount: 10000, due: '2026-11-03' }, { name: 'Unclear', amount: 1, due: 'soon' }, { name: 'Bad date', amount: 1, due: '2026-02-30' }],
      debt: [{ name: 'Loan', amount: 20000, due: 'when Dad pays' }, { name: 'Last', amount: 5, due: 'Last day' }],
    },
    {
      schemaVersion: 2,
      income: 'bad',
      dailySpend: [{ id: 'spend-1', amount: 250, category: 'cat-food', date: '2026-10-08', note: 'Lunch' }, { amount: 3, date: 'nope' }, null],
      categories: [{ id: 'cat-food', name: 'Food' }, { name: '  ' }],
    },
    {
      schemaVersion: 3,
      income: 50000,
      recurring: [{ id: 'r', name: 'Rent', amount: 1, dayOfMonth: 'last', note: 'n' }, { id: 'r2', name: 'X', amount: 2, dayOfMonth: 0, note: '' }],
      oneOffs: [{ id: 'o', name: 'O', amount: 3, date: '2026-01-01', note: '' }],
      debts: [{ id: 'd', name: 'D', amount: 4, dayOfMonth: 12, endDate: '2026-13-01', note: '' }],
      dailySpend: [],
      categories: [],
      paidOccurrences: [{ kind: 'debt', itemId: 'd', date: '2026-01-12' }, { kind: 'bogus', itemId: 'd', date: '2026-01-12' }, { kind: 'debt', itemId: 5, date: '2026-01-12' }],
    },
    {
      schemaVersion: 4,
      income: 1,
      obol: {
        start: '2026-11-10', nextPayday: '2026-11-28', frequency: 'monthly', expectedIncome: 60000, openingBalance: 87300, reserveBills: true,
        capturedSpend: { a: 5 }, received: [{ id: 'i', amount: 10, date: '2026-11-11', note: '' }], payments: [], carried: [], sources: [],
      },
    },
    { schemaVersion: 5 },
    { schemaVersion: 4, obol: { start: '2026-11-10', nextPayday: '2026-11-01' } },
  ]
  write('migrate', { cases: inputs.map((input) => ({ input, result: capture(() => migrateState(input)) })) })
})

it('cycle', () => {
  const frequencies: Frequency[] = ['monthly', 'twice-monthly', 'fortnightly', 'weekly']
  const dates = ['2026-01-01', '2026-01-14', '2026-01-15', '2026-01-30', '2026-01-31', '2026-02-28', '2028-02-29', '2026-12-31', '2026-12-15']
  const next = frequencies.flatMap((frequency) => dates.map((date) => ({ date, frequency, next: nextPayday(date, frequency) })))

  const scenarios: unknown[] = []
  const configure = (state: AppState, date: string, reserveBills: boolean, balance: number) =>
    configureCycle(state, { nextPayday: '2026-03-28', frequency: 'monthly', expectedIncome: 60000, balance, reserveBills }, date)

  for (const reserveBills of [true, false]) {
    for (const balance of [87300, 1000]) {
      const start = baseState()
      const steps: unknown[] = []
      let s = configure(start, '2026-02-27', reserveBills, balance)
      steps.push({ op: 'configure', state: s })
      for (const d of ['2026-02-27', '2026-02-28', '2026-03-01', '2026-03-27', '2026-03-28']) steps.push({ op: 'allowance', date: d, result: allowance(s, d) })
      s = { ...s, dailySpend: [...s.dailySpend, { id: 'new1', amount: 333.33, category: 'cat-food', date: '2026-03-01', note: '' }] }
      s = { ...s, dailySpend: s.dailySpend.map((x) => (x.id === 's3' ? { ...x, amount: 1500 } : x)).filter((x) => x.id !== 's2') }
      steps.push({ op: 'edit-spend', state: s, result: allowance(s, '2026-03-01') })
      const bill = allowance(s, '2026-03-01').bills[0]
      if (bill) {
        s = payBill(s, bill, '2026-03-01')
        steps.push({ op: 'pay', bill, state: s, result: allowance(s, '2026-03-01') })
      }
      s = { ...s, obol: { ...s.obol!, received: [...s.obol!.received, { id: 'r1', amount: 2500, date: '2026-03-02', note: '' }] } }
      steps.push({ op: 'receive', state: s, result: allowance(s, '2026-03-02') })
      const rolled = rollover(s, 61000.5, '2026-04-02')
      steps.push({ op: 'rollover', date: '2026-04-02', received: 61000.5, state: rolled, result: allowance(rolled, '2026-04-02') })
      steps.push({ op: 'configure-error', result: capture(() => configureCycle(s, { nextPayday: '2026-03-01', frequency: 'monthly', expectedIncome: 1, balance: 1, reserveBills }, '2026-03-01')) })
      scenarios.push({ reserveBills, balance, start, steps })
    }
  }

  const expressions = ['500 + 700', '10 + 2 × 3', '1 / 0', '1 +', 'alert(1)', '', '.5+.5', '100-250', '7÷2', '3−1', '1e3', '0.1+0.2', '12.345', '2*3*4/5-1', '999999999999+1', '5..5']
  write('cycle', {
    nextPayday: next,
    scenarios,
    evaluateAmount: expressions.map((expression) => ({ expression, value: evaluateAmount(expression) })),
  })
})

it('format', () => {
  const amounts = [0, -0, 1, 12.5, 1234.567, 1234.565, 0.005, -1234.5, 1000000, 99.999, 0.1 + 0.2, 45000]
  const dates = ['2026-01-01', '2026-02-28', '2028-02-29', '2026-10-20', '2026-12-31']
  write('format', {
    money: amounts.map((amount) => ({ amount, text: formatMoney(amount) })),
    dates: dates.map((date) => ({ date, short: formatShortDate(date), long: formatLongDate(date), monthYear: formatMonthYear(date) })),
  })
})
