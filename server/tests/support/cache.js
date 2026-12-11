// A stand-in for the Workers Cache API (caches.default): match and put by
// URL, honouring the response's max-age against the test clock.

export class FakeCache {
  constructor(clock) {
    this.clock = clock;
    this.store = new Map();
    this.hits = 0;
    this.misses = 0;
    this.puts = 0;
  }

  key(request) {
    return typeof request === 'string' ? request : request.url;
  }

  async match(request) {
    const entry = this.store.get(this.key(request));
    if (!entry || this.clock() >= entry.expires) {
      this.misses++;
      return undefined;
    }
    this.hits++;
    return new Response(entry.body, { headers: entry.headers });
  }

  async put(request, response) {
    const age = /max-age=(\d+)/.exec(response.headers.get('Cache-Control') ?? '');
    if (!age) return;
    this.puts++;
    this.store.set(this.key(request), {
      body: await response.text(),
      headers: [...response.headers],
      expires: this.clock() + Number(age[1]),
    });
  }

  async delete(request) {
    return this.store.delete(this.key(request));
  }
}
