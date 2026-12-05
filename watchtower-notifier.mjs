// Kullanım:
// TIMELOCK_ADDR=0x... WEBHOOK_URL=https://discord.com/api/webhooks/... node watchtower-notifier.mjs

const RPC_URL = process.env.MONAD_RPC_URL || "https://testnet-rpc.monad.xyz";
const TIMELOCK_ADDR = (process.env.TIMELOCK_ADDR || "").toLowerCase();
const WEBHOOK_URL = process.env.WEBHOOK_URL || "";
const POLL_MS = Number(process.env.POLL_MS || 15000);

// OpenZeppelin TimelockController CallScheduled topic0
const CALL_SCHEDULED_TOPIC =
  "0x4cf4410cc57040e44862ef0f45f3dd5a5e02db8eb8add648d4b0e236f1d07dca";

const CRITICAL_SELECTORS = {
  "0x3659cfe6": "upgradeTo(address)",
  "0x4f1ef286": "upgradeToAndCall(address,bytes)",
  "0xf2fde38b": "transferOwnership(address)",
  "0x2f2ff15d": "grantRole(bytes32,address)",
  "0x64d62353": "updateDelay(uint256)",
};

let lastBlock = null;

async function rpc(method, params = []) {
  const res = await fetch(RPC_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params }),
  });
  const json = await res.json();
  if (json.error) throw new Error(json.error.message);
  return json.result;
}

async function getLogsDynamic(fromBlock, toBlock) {
  const chunks = [2000, 1000, 500];
  let idx = 0;
  let cursor = fromBlock;
  const out = [];

  while (cursor <= toBlock) {
    const end = Math.min(cursor + chunks[idx] - 1, toBlock);
    try {
      const logs = await rpc("eth_getLogs", [{
        address: TIMELOCK_ADDR,
        topics: [CALL_SCHEDULED_TOPIC],
        fromBlock: "0x" + cursor.toString(16),
        toBlock: "0x" + end.toString(16),
      }]);
      out.push(...logs);
      cursor = end + 1;
    } catch (e) {
      if (idx < chunks.length - 1) idx++;
      else throw e;
    }
  }
  return out;
}

async function notify(message) {
  console.log(`[${new Date().toISOString()}] ${message}`);
  if (!WEBHOOK_URL) return;
  await fetch(WEBHOOK_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ content: message }),
  }).catch((e) => console.error("Webhook hatası:", e.message));
}

async function poll() {
  if (!TIMELOCK_ADDR || !TIMELOCK_ADDR.startsWith("0x")) {
    console.log("Uyarı: TIMELOCK_ADDR tanımlı değil. Demo kontrol modunda bekleniyor...");
    return;
  }
  try {
    const latestHex = await rpc("eth_blockNumber");
    const latest = parseInt(latestHex, 16);
    if (lastBlock === null) {
      lastBlock = Math.max(0, latest - 500);
    }
    if (latest <= lastBlock) return;

    const logs = await getLogsDynamic(lastBlock + 1, latest);
    for (const log of logs) {
      const opId = log.topics[1];
      const dataHex = (log.data || "").toLowerCase();
      const matched = Object.entries(CRITICAL_SELECTORS).find(([sel]) =>
        dataHex.includes(sel.slice(2))
      );
      const tag = matched ? `KRİTİK (${matched[1]})` : "Yeni CallScheduled";
      await notify(
        `🚨 NadTrail Watchtower | ${tag}\nTimelock: ${TIMELOCK_ADDR}\nOpID: ${opId}\nBlok: #${parseInt(log.blockNumber, 16)}`
      );
    }
    lastBlock = latest;
  } catch (err) {
    console.error("Tarama hatası:", err.message);
  }
}

console.log(`NadTrail Watchtower Notifier başlatıldı -> ${RPC_URL}`);
poll();
setInterval(poll, POLL_MS);
