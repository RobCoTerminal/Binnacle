// A stand-in for Cloudflare's D1 binding over Node's built-in SQLite, in
// memory: prepare, bind, first, all, run and batch, with D1's result shapes.
// Like D1 it refuses undefined bindings; it also refuses booleans, so the
// Worker's own conversion is what's tested. Every statement run is logged.

import { readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';

const SCHEMA = new URL('../../schema.sql', import.meta.url);

export class FakeD1 {
  constructor() {
    this.db = new DatabaseSync(':memory:');
    this.db.exec(readFileSync(SCHEMA, 'utf8'));
    this.log = [];
    this.failure = null; // set to an Error to make every call throw it
  }

  prepare(sql) {
    return new FakeStatement(this, sql, []);
  }

  async batch(statements) {
    this.check();
    this.db.exec('BEGIN');
    try {
      const out = statements.map((s) => s.execute());
      this.db.exec('COMMIT');
      return out;
    } catch (err) {
      this.db.exec('ROLLBACK');
      throw err;
    }
  }

  check() {
    if (this.failure) throw this.failure;
  }

  // Every table's rows, for tests that look at what's stored.
  dump() {
    const tables = this.db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().map((r) => r.name);
    return Object.fromEntries(tables.map((t) => [t, this.db.prepare(`SELECT * FROM ${t}`).all().map((r) => ({ ...r }))]));
  }

  rows(table) {
    return this.dump()[table];
  }

  columns(table) {
    return this.db.prepare(`PRAGMA table_info(${table})`).all().map((r) => ({ name: r.name, type: r.type }));
  }

  ran(pattern) {
    return this.log.filter((sql) => pattern.test(sql)).length;
  }
}

class FakeStatement {
  constructor(d1, sql, args) {
    this.d1 = d1;
    this.sql = sql;
    this.args = args;
  }

  bind(...args) {
    for (const a of args) {
      if (a === undefined) throw new Error('D1_TYPE_ERROR: Type undefined is not supported');
      if (typeof a === 'boolean') throw new Error('test stand-in: booleans must be converted by the Worker');
    }
    return new FakeStatement(this.d1, this.sql, args);
  }

  execute() {
    this.d1.log.push(this.sql);
    const rows = this.d1.db.prepare(this.sql).all(...this.args).map((r) => ({ ...r }));
    const changes = this.d1.db.prepare('SELECT changes() AS n').get().n;
    return { results: rows, success: true, meta: { changes } };
  }

  async all() {
    this.d1.check();
    return this.execute();
  }

  async run() {
    this.d1.check();
    return this.execute();
  }

  async first(column) {
    this.d1.check();
    const row = this.execute().results[0] ?? null;
    return column ? (row?.[column] ?? null) : row;
  }
}
