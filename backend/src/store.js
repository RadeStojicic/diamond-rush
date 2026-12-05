// Tiny JSON-file store: data/orders.json and data/players.json (git-ignored). Enough for a hackathon.
// Writes go to a temp file first, then rename, so a crash never leaves half a file.
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import path from "node:path";

export const FREE_SKINS = ["default"];

export class Store {
  constructor(dataDir) {
    this.dataDir = dataDir;
    mkdirSync(dataDir, { recursive: true });
    this.orders = this.#read("orders.json");
    this.players = this.#read("players.json");
  }

  #read(name) {
    const file = path.join(this.dataDir, name);
    if (!existsSync(file)) return {};
    return JSON.parse(readFileSync(file, "utf8"));
  }

  #write(name, data) {
    const file = path.join(this.dataDir, name);
    writeFileSync(file + ".tmp", JSON.stringify(data, null, 2));
    renameSync(file + ".tmp", file);
  }

  getOrder(id) {
    return this.orders[id] ?? null;
  }

  listOrders() {
    return Object.values(this.orders);
  }

  saveOrder(order) {
    this.orders[order.id] = order;
    this.#write("orders.json", this.orders);
    return order;
  }

  updateOrder(id, changes) {
    const order = this.getOrder(id);
    if (!order) return null;
    return this.saveOrder({ ...order, ...changes, updatedAt: new Date().toISOString() });
  }

  getSkins(playerId) {
    return [...new Set([...FREE_SKINS, ...(this.players[playerId]?.skins ?? [])])];
  }

  hasSkin(playerId, skinId) {
    return this.getSkins(playerId).includes(skinId);
  }

  addSkin(playerId, skinId, extra = {}) {
    const player = this.players[playerId] ?? { skins: [...FREE_SKINS] };
    if (!player.skins.includes(skinId)) player.skins.push(skinId);
    this.players[playerId] = { ...player, ...extra };
    this.#write("players.json", this.players);
  }
}
