# NadTrail Watchtower

**Monad Timelock İzleyici & Onchain Sybil-Dirençli İtibar Altyapısı**  
**Monad Timelock Monitor & Onchain Sybil-Resistant Reputation Infrastructure**

## Türkçe

### Problem ve çözüm

Timelock işlemleri yürütülmeden önce kritik değişiklikleri görünür kılmak ve gözcülerin katkılarını zincir üzerinde kaydetmek için üç parçalı bir prototip:

- **Gözetleme Kanıtı (Proof of Vigilance):** Gözcüler, bir timelock operation ID, fonksiyon seçicisi, risk seviyesi ve not ile inceleme kaydı gönderebilir.
- **İtibar ve anomali filtresi:** Aynı gözcünün aynı operation ID'yi tekrar incelemesi engellenir; 60 saniye cooldown uygulanır. 10 dakikalık pencerede dördüncü incelemeden sonraki incelemeler anomali işaretler ve puan kazandırmaz.
- **Şeffaflık:** Web arayüzü zaman kilidi olaylarını, finalized durumunu ve 4-byte fonksiyon seçicilerini gösterir. Notifier yeni `CallScheduled` olaylarını izleyebilir ve kritik seçicileri etiketleyebilir.

> **Güven modeli:** İncelemeler izin gerektirmeden gönderilen gözcü beyanlarıdır; kontrat, verilen operation ID'nin gerçek bir timelock olayı olduğunu doğrulamaz. Demo verileri sentetiktir. Bunları gerçek bir olay gibi zincire yazmayın veya gerçek gözetleme kanıtı olarak sunmayın.

### Dağıtım

- **Ağ:** Monad Testnet
- **Chain ID:** `10143`
- **NadTrailWatchtower:** `0x0FA9C5B1C659d86cc5e145EF5D9b63c347D1F0fC`
- **Kaynak doğrulaması:** Beklemede

### Mimari

1. [`src/NadTrailWatchtower.sol`](./src/NadTrailWatchtower.sol) — incelemeleri, gözcü puanlarını, aktif günleri ve anomali bayraklarını zincir üzerinde saklar; `getAgentSignal` ile sinyal sunar.
2. [`nadtrail-watchtower.html`](./nadtrail-watchtower.html) — Monad Testnet RPC ve MetaMask ile çalışan statik arayüz; demo modu yerel/sentetik veridir.
3. [`watchtower-notifier.mjs`](./watchtower-notifier.mjs) — Timelock `CallScheduled` loglarını tarar ve isteğe bağlı Discord webhook'una uyarı gönderir.

### Hızlı başlangıç

Foundry ve Node.js 18+ gerekir. `.env` dosyasını Git'e eklemeyin; `.gitignore` bu dosyayı yok sayar.

```dotenv
MONAD_RPC_URL=https://testnet-rpc.monad.xyz
PRIVATE_KEY=0x<test-cuzdan-anahtari>
```

```bash
export PATH="$HOME/.foundry/bin:$PATH"
source .env
forge build
forge test
```

Arayüz statik HTML'dir, ayrıca frontend derleme adımı yoktur:

```bash
python3 -m http.server 8080
```

Tarayıcıda <http://localhost:8080/nadtrail-watchtower.html> adresini açın. MetaMask'ta Monad Testnet'i (10143) seçin. Sayfadaki demo verileri zincirde gerçek olaylar değildir.

Notifier için gerçek bir TimelockController adresi ve isteğe bağlı Discord webhook'u tanımlayın:

```bash
export TIMELOCK_ADDR=0x<timelock-controller-adresi>
export WEBHOOK_URL=https://discord.com/api/webhooks/<webhook>
node watchtower-notifier.mjs
```

`WEBHOOK_URL` isteğe bağlıdır. Webhook URL'sini veya özel anahtarları kaynak koduna, README'ye ya da Git'e koymayın.

### Jüri için 2 dakikalık demo

1. **0:00–0:25** — Arayüzü açın ve **Örnek Veriyle Dene (Demo)** ile sentetik işlemleri yükleyin.
2. **0:25–0:55** — Kritik `upgradeTo` örneğini seçin; operation ID, risk seviyesi ve seçicinin nasıl doldurulduğunu gösterin. Bunun sentetik olduğunu belirtin.
3. **0:55–1:25** — Gerçek testnet gözcü puanını `getAgentSignal` ile okuyun; contract adresini ve chain ID'yi gösterin.
4. **1:25–2:00** — Notifier'ın gerçek bir timelock adresi ve testnet RPC ile nasıl çalıştırıldığını açıklayın. Zincire inceleme gönderecekseniz yalnızca gerçekten gözlemlenmiş bir olay kullanın ve MetaMask işlem ayrıntılarını onaydan önce kontrol edin.

## English

### Overview

NadTrail Watchtower is a three-layer prototype for surfacing critical timelock operations before execution and recording watcher-submitted reviews on Monad Testnet. It combines onchain reputation signals, a browser dashboard, and an optional event notifier.

- **Proof of Vigilance:** A watcher can submit a review containing an operation ID, function selector, risk level, and note.
- **Reputation and anomaly controls:** Duplicate reviews per watcher and operation are rejected; a 60-second cooldown applies. Reviews beyond four in a 10-minute window trigger an anomaly flag and earn no points.
- **Transparency:** The UI presents timelock events, finality status, and 4-byte selectors. The notifier watches `CallScheduled` logs and labels recognized critical selectors.

**Trust-model caveat:** Reviews are permissionless watcher claims. The contract does not verify that a submitted operation ID corresponds to a real timelock event. Demo operations are synthetic and must not be presented or recorded as genuine observations.

### Deployment and components

- **Network:** Monad Testnet (`10143`)
- **Contract:** `0x0FA9C5B1C659d86cc5e145EF5D9b63c347D1F0fC`
- **Source verification:** Pending
- **Contract:** [`src/NadTrailWatchtower.sol`](./src/NadTrailWatchtower.sol) stores reviews, scores, active days, and anomaly flags.
- **Dashboard:** [`nadtrail-watchtower.html`](./nadtrail-watchtower.html) is a static MetaMask/RPC UI; no frontend build step is required.
- **Notifier:** [`watchtower-notifier.mjs`](./watchtower-notifier.mjs) polls timelock events and can post alerts to Discord.

### Quick start

Requirements: Foundry and Node.js 18+. Keep `.env` out of Git.

```bash
export PATH="$HOME/.foundry/bin:$PATH"
source .env
forge build
forge test
python3 -m http.server 8080
```

Open <http://localhost:8080/nadtrail-watchtower.html> and select Monad Testnet in MetaMask. For the notifier, set `TIMELOCK_ADDR` and optionally `WEBHOOK_URL`, then run `node watchtower-notifier.mjs`. Never commit private keys or webhook URLs.

### Two-minute judge demo

Load the local demo data, select the critical sample to show the review fields, and explain that the operation is synthetic. Read the deployed contract signal and show the network/address. Finish by describing the notifier on a real timelock. Only submit an onchain review for an operation that was actually observed; inspect the MetaMask transaction before approving it.
