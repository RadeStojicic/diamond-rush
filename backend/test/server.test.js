import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { createApp } from "../src/server.js";

async function withServer(fn) {
  const server = createApp({ dataDir: mkdtempSync(path.join(tmpdir(), "dr-test-")) }).listen(0);
  await new Promise((r) => server.once("listening", r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const origLog = console.log;
  console.log = () => {};
  try {
    await fn(base);
  } finally {
    console.log = origLog;
    server.close();
  }
}

test("health and catalog", async () => {
  await withServer(async (base) => {
    assert.deepEqual(await (await fetch(`${base}/api/health`)).json(), { ok: true });
    const cat = await (await fetch(`${base}/api/catalog`)).json();
    assert.equal(cat.currency, "RSD");
    assert.ok(cat.skins.gold);
  });
});

test("return URL accepts POST form and GET", async () => {
  await withServer(async (base) => {
    const post = await fetch(`${base}/api/payment/return`, {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: "responseCode=00&merchantPaymentId=SF1",
    });
    assert.equal(post.status, 200);
    assert.match(await post.text(), /Payment received/);

    const get = await fetch(`${base}/api/payment/return?responseCode=99&responseMsg=%3Cb%3EDeclined`);
    const html = await get.text();
    assert.match(html, /Payment not completed/);
    assert.match(html, /&lt;b&gt;Declined/);
  });
});
