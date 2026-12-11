// Best-effort limits kept in the isolate's memory: nothing is written to D1
// and nothing outlives the isolate. A busy harbour runs many isolates, so these
// only blunt a burst; the edge's WAF rule and D1's counters are the real limits.

export class Window {
  constructor(limit, seconds, capacity = 20000) {
    this.limit = limit;
    this.seconds = seconds;
    this.capacity = capacity;
    this.map = new Map();
  }

  // Counts one hit for `key`; returns 0 if allowed, else seconds to wait.
  hit(key, now) {
    let w = this.map.get(key);
    if (!w || now >= w.start + this.seconds) {
      if (this.map.size >= this.capacity) this.prune(now);
      w = { start: now, n: 0 };
      this.map.set(key, w);
    }
    if (w.n >= this.limit) return w.start + this.seconds - now;
    w.n++;
    return 0;
  }

  prune(now) {
    for (const [key, w] of this.map) if (now >= w.start + this.seconds) this.map.delete(key);
    if (this.map.size >= this.capacity) this.map.clear();
  }
}
