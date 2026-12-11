// A thin layer over the D1 binding: positional arguments, booleans as 0/1, and
// one error type for anything the database refuses, so the Worker can answer
// 503 "harbour_closed" when D1's daily allowance is used up.

export class DbError extends Error {
  constructor(cause) {
    super(String(cause?.message ?? cause));
    this.name = 'DbError';
  }

  // D1's exact wording past the free plan's daily limits isn't verified, so this
  // reads any message about a limit, quota or allowance as "closed until 00:00 UTC".
  get exhausted() {
    return /exceed|limit|quota|allowance|too many/i.test(this.message);
  }
}

const value = (v) => (v === undefined ? null : typeof v === 'boolean' ? (v ? 1 : 0) : v);

export function database(binding) {
  if (!binding) throw new DbError('The DB binding is missing');
  const statement = (sql, args) => binding.prepare(sql).bind(...args.map(value));
  return {
    async all(sql, ...args) {
      try {
        return (await statement(sql, args).all()).results ?? [];
      } catch (err) {
        throw new DbError(err);
      }
    },
    async first(sql, ...args) {
      return (await this.all(sql, ...args))[0] ?? null;
    },
    async run(sql, ...args) {
      try {
        return (await statement(sql, args).run()).meta?.changes ?? 0;
      } catch (err) {
        throw new DbError(err);
      }
    },
    // One round trip and one transaction. Each entry is [sql, ...args]; the
    // answer is each statement's rows (empty for writes without RETURNING).
    async batch(list) {
      if (list.length === 0) return [];
      try {
        const results = await binding.batch(list.map(([sql, ...args]) => statement(sql, args)));
        return results.map((r) => r.results ?? []);
      } catch (err) {
        throw new DbError(err);
      }
    },
  };
}
