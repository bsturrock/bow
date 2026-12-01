// The satchel: small quest things the hunter has pocketed (not what's carried in both arms, which
// shows in the hands). A strip of chips above the weapon slots; empty, it hides.

const svg = (body) => `<svg viewBox="0 0 24 24" width="18" height="18">${body}</svg>`;

export const ITEMS = {
  crank: {
    name: 'Sluice crank',
    color: '#d0b27a',
    icon: svg('<path d="M5 19l9-9" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"/><path d="M14 10V4h5" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linejoin="round"/><circle cx="5" cy="19" r="2.2" fill="currentColor"/>'),
  },
  shard: {
    name: 'Star-glass shard',
    color: '#5ff2e0',
    icon: svg('<path d="M12 2l4 8-4 12-4-12z" fill="currentColor" opacity=".9"/><path d="M12 2l4 8H8z" fill="#fff" opacity=".5"/>'),
  },
};

export class Inventory {
  constructor(game) {
    this.game = game;
    this.items = [];
    this.el = document.getElementById('inv');
  }

  has(id) {
    return this.items.includes(id);
  }

  add(id) {
    if (this.has(id) || !ITEMS[id]) return;
    this.items.push(id);
    this.render(id);
  }

  remove(id) {
    const i = this.items.indexOf(id);
    if (i < 0) return;
    this.items.splice(i, 1);
    this.render();
  }

  render(fresh = null) {
    if (!this.el) return;
    this.el.classList.toggle('empty', !this.items.length);
    this.el.innerHTML = this.items
      .map((id) => {
        const it = ITEMS[id];
        return `<div class="item${id === fresh ? ' fresh' : ''}" data-id="${id}" style="--c:${it.color}">${it.icon}<span>${it.name}</span></div>`;
      })
      .join('');
  }
}
