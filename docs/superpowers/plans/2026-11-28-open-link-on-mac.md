# Abrir no Mac — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Compartilhar um link no Android com "Abrir no Mac" e ele abrir na hora no navegador padrão do Mac; de quebra, texto compartilhado com o "masterSync" normal chega à Conversa.

**Architecture:** Nova mensagem `openUrl` (campo `text`) do Android ao Mac pela conexão pareada existente. No Android, uma atividade transparente recebe `ACTION_SEND text/plain`, extrai a primeira URL http(s), envia pelo `NexusController` e fecha com um Toast. No Mac, o despacho do `NexusModel` valida a URL e abre com `NSWorkspace`.

**Tech Stack:** Swift 5.9 / SwiftUI / XCTest (macOS 14+); Kotlin / Compose / JUnit (Android 10+).

**Spec:** `docs/superpowers/specs/2026-11-28-open-link-on-mac-design.md`

## Global Constraints

- Só esquemas `http` e `https` (sem diferenciar maiúsculas), host não vazio, URL com no máximo 2048 bytes UTF-8 — validado nos dois lados.
- Textos de interface em português: rótulo "Abrir no Mac"; Toasts "Enviado ao Mac", "Nenhum link para abrir", "Abra o masterSync e conecte ao Mac"; aviso no Mac "Link aberto do celular" e "Link recusado".
- Funciona nas duas edições (código em `src/main`), sem permissão nova.
- Commits sem trailer `Co-Authored-By`.
- Não gerar ZIP do Mac nem instalar APK ao fim de cada tarefa; só testes unitários.

## Review Focus

- Texto do Chrome no formato "Título da página\nhttps://…" → extrai só a URL.
- Link no fim de frase ("veja https://x.com/a.") ou entre parênteses → sem a pontuação final `.,;:!?)]}>"'`.
- `javascript:`, `file:///`, `intent://`, `ftp://`, `https://` sem host → recusado nos dois lados.
- Esquema em maiúsculas (`HTTPS://Exemplo.com`) → aceito.
- Mac não conectado ou app Android sem processo ativo → Toast "Abra o masterSync e conecte ao Mac", nada enviado.

---

### Task 1: Mac abre o link recebido

**Files:**
- Create: `macOS/Sources/NexusMasterSync/LinkOpener.swift`
- Modify: `macOS/Sources/NexusMasterSync/NexusModel.swift` (função `receive(_:peer:)`, perto de `case "chat", "chatAck"`, ~linha 1201)
- Modify: `docs/PROTOCOLO.md` (seção "Mensagens após autenticação")
- Test: `macOS/Tests/NexusCoreTests/LinkOpenerTests.swift`

**Interfaces:**
- Produces: `enum LinkOpener { static func validURL(_ text: String?) -> URL? }`

- [ ] **Step 1: Write the failing test** (`@testable import NexusMasterSync`)

```swift
final class LinkOpenerTests: XCTestCase {
    func testAcceptsHttpAndHttps() {
        XCTAssertEqual(LinkOpener.validURL("https://exemplo.com/a?b=1")?.absoluteString, "https://exemplo.com/a?b=1")
        XCTAssertNotNil(LinkOpener.validURL("http://exemplo.com"))
        XCTAssertNotNil(LinkOpener.validURL("HTTPS://Exemplo.com"))
        XCTAssertNotNil(LinkOpener.validURL("  https://exemplo.com \n"))
    }
    func testRejectsOtherSchemesAndJunk() {
        for bad in ["javascript:alert(1)", "file:///etc/passwd", "intent://x#Intent;end", "ftp://x.com",
                    "https://", "https:///caminho", "exemplo.com", "", nil] as [String?] {
            XCTAssertNil(LinkOpener.validURL(bad), "\(bad ?? "nil")")
        }
    }
    func testRejectsTooLong() {
        XCTAssertNil(LinkOpener.validURL("https://x.com/" + String(repeating: "a", count: 2040)))
        XCTAssertNotNil(LinkOpener.validURL("https://x.com/" + String(repeating: "a", count: 2000)))
    }
}
```

- [ ] **Step 2: Run** `swift test --package-path macOS --filter LinkOpenerTests` — Expected: FAIL (`LinkOpener` não existe).

- [ ] **Step 3: Implement `LinkOpener.validURL(_:)`** — trim espaços/quebras, recusar vazio e > 2048 bytes UTF-8, `URLComponents`, esquema lowercased ∈ {http, https}, `host` não vazio, devolver `components.url`.

- [ ] **Step 4: Run** o mesmo comando — Expected: PASS.

- [ ] **Step 5: Despacho no `NexusModel.receive`** — novo caso:

```swift
case "openUrl":
    guard online.contains(peer) else { return }
    if let url = LinkOpener.validURL(message.text) {
        NSWorkspace.shared.open(url)
        actionFeedback = "Link aberto do celular"
        addEvent("Link aberto do celular", "safari")
    } else {
        actionFeedback = "Link recusado"
    }
```

- [ ] **Step 6: Documentar** em `docs/PROTOCOLO.md`, depois do item de `ringPhone`: "- `openUrl` (Android → Mac) leva em `text` uma URL `http`/`https` de até 2048 bytes. O Mac valida esquema e host e abre no navegador padrão; qualquer outra coisa é recusada. Versões anteriores ignoram a mensagem."

- [ ] **Step 7: Run** `swift test --package-path macOS` — Expected: todos passam.

- [ ] **Step 8: Commit**

```bash
git add macOS/Sources/NexusMasterSync/LinkOpener.swift macOS/Sources/NexusMasterSync/NexusModel.swift macOS/Tests/NexusCoreTests/LinkOpenerTests.swift docs/PROTOCOLO.md
git commit -m "feat(mac): abre no navegador o link enviado pelo celular (openUrl)"
```

### Task 2: "Abrir no Mac" no Compartilhar do Android

**Files:**
- Create: `android/app/src/main/java/com/nexus/mastersync/services/SharedLink.kt`
- Create: `android/app/src/main/java/com/nexus/mastersync/OpenOnMacActivity.kt`
- Modify: `android/app/src/main/java/com/nexus/mastersync/NexusApplication.kt` (`NexusController`, junto de `sendChat`)
- Modify: `android/app/src/main/AndroidManifest.xml`
- Modify: `android/app/src/main/res/values/styles.xml`
- Test: `android/app/src/test/java/com/nexus/mastersync/services/SharedLinkTest.kt`

**Interfaces:**
- Consumes: mensagem `openUrl` com campo `text` (Task 1).
- Produces: `object SharedLink { fun extract(text: String?): String? }`; `NexusController.openOnMac(url: String): Boolean`.

- [ ] **Step 1: Write the failing test**

```kotlin
class SharedLinkTest {
    @Test fun extractsUrlFromChromeShare() {
        assertEquals("https://exemplo.com/artigo", SharedLink.extract("Título da página\nhttps://exemplo.com/artigo"))
        assertEquals("http://x.com/a?b=1", SharedLink.extract("http://x.com/a?b=1"))
        assertEquals("HTTPS://Exemplo.com", SharedLink.extract("veja HTTPS://Exemplo.com agora"))
    }
    @Test fun stripsTrailingPunctuation() {
        assertEquals("https://x.com/a", SharedLink.extract("veja https://x.com/a."))
        assertEquals("https://x.com/a", SharedLink.extract("(https://x.com/a)"))
    }
    @Test fun firstLinkWins() {
        assertEquals("https://um.com", SharedLink.extract("https://um.com e https://dois.com"))
    }
    @Test fun rejectsOtherSchemesAndJunk() {
        listOf("javascript:alert(1)", "file:///sdcard/x", "intent://x#Intent;end", "ftp://x.com",
            "https://", "exemplo.com", "", null).forEach { assertNull(it, SharedLink.extract(it)) }
    }
    @Test fun rejectsTooLong() {
        assertNull(SharedLink.extract("https://x.com/" + "a".repeat(2040)))
    }
}
```

- [ ] **Step 2: Run** `cd android && ./gradlew :app:testFullDebugUnitTest --tests '*SharedLinkTest'` — Expected: FAIL (não compila).

- [ ] **Step 3: Implement `SharedLink.extract`** — regex `(?i)\bhttps?://\S+`, primeira ocorrência, remover repetidamente da direita os caracteres `.,;:!?)]}>"'`, exigir host não vazio (`java.net.URI(it).host`, em `runCatching`) e ≤ 2048 bytes UTF-8; senão `null`.

- [ ] **Step 4: Run** o mesmo comando — Expected: PASS.

- [ ] **Step 5: `NexusController.openOnMac(url: String): Boolean`** — `val peer = client.status.value.connected?.id ?: return false`; `return client.sendTo(peer, Wire.message("openUrl").put("text", url))`.

- [ ] **Step 6: `OpenOnMacActivity : Activity()`** — em `onCreate`: `val url = SharedLink.extract(intent.getStringExtra(Intent.EXTRA_TEXT))`; mensagem = `null` → "Nenhum link para abrir"; `(application as NexusApplication).nexus.openOnMac(url)` true → "Enviado ao Mac", false → "Abra o masterSync e conecte ao Mac"; `Toast.makeText(applicationContext, msg, Toast.LENGTH_SHORT).show()`; `finish()`. Sem `setContent`.

- [ ] **Step 7: Manifesto e tema** — em `styles.xml`, `<style name="Theme.Nexus.Invisible" parent="android:style/Theme.Translucent.NoTitleBar"/>`. No manifesto:

```xml
<activity android:name=".OpenOnMacActivity" android:exported="true"
    android:label="Abrir no Mac" android:icon="@drawable/ic_nexus_launcher"
    android:theme="@style/Theme.Nexus.Invisible" android:excludeFromRecents="true"
    android:noHistory="true" android:taskAffinity="" android:launchMode="singleInstance">
    <intent-filter>
        <action android:name="android.intent.action.SEND"/>
        <category android:name="android.intent.category.DEFAULT"/>
        <data android:mimeType="text/plain"/>
    </intent-filter>
</activity>
```

(Se `ic_nexus_launcher` não for o ícone usado pela atividade principal, usar o mesmo `android:icon` dela.)

- [ ] **Step 8: Run** `cd android && ./gradlew :app:testFullDebugUnitTest :app:testDirectDebugUnitTest :app:assembleFullDebug` — Expected: BUILD SUCCESSFUL, todos os testes passam.

- [ ] **Step 9: Commit**

```bash
git add android/app/src/main/java/com/nexus/mastersync/services/SharedLink.kt android/app/src/main/java/com/nexus/mastersync/OpenOnMacActivity.kt android/app/src/main/java/com/nexus/mastersync/NexusApplication.kt android/app/src/main/AndroidManifest.xml android/app/src/main/res/values/styles.xml android/app/src/test/java/com/nexus/mastersync/services/SharedLinkTest.kt
git commit -m "feat(android): 'Abrir no Mac' no Compartilhar envia o link e abre no navegador do Mac"
```

> `styles.xml` já tem mudanças não commitadas desta branch: usar `git add -p` e incluir só o novo estilo.

### Task 3: Texto compartilhado com "masterSync" chega à Conversa

**Files:**
- Modify: `android/app/src/main/java/com/nexus/mastersync/MainActivity.kt` (`handle`, ~linha 315; estado `shared`, ~linha 50; chamada de `NexusScreen`, ~linha 265)
- Modify: `android/app/src/main/java/com/nexus/mastersync/ui/NexusScreen.kt` (parâmetros e chamada de `ConversationScreen`, ~linhas 82 e 165)
- Modify: `android/app/src/main/java/com/nexus/mastersync/ui/conversation/ConversationScreen.kt` (assinatura ~linha 83, `draft` ~linha 97)

**Interfaces:**
- Produces: `ConversationScreen(..., sharedText: String?, clearSharedText: () -> Unit, ...)` e os mesmos dois parâmetros em `NexusScreen`.

Decisão: o texto entra como **rascunho** no campo da Conversa (o usuário toca em enviar), não é enviado sozinho.

- [ ] **Step 1: `MainActivity`** — `private val sharedText = mutableStateOf<String?>(null)`; em `handle`, no ramo `ACTION_SEND`, se não houver `stream` válido, `sharedText.value = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()?.takeIf { it.isNotEmpty() }`; passar `sharedText = sharedText.value, clearSharedText = { sharedText.value = null }` ao `NexusScreen`.

- [ ] **Step 2: `NexusScreen`** — receber e repassar os dois parâmetros ao `ConversationScreen`.

- [ ] **Step 3: `ConversationScreen`** — `LaunchedEffect(sharedText) { sharedText?.let { draft = it.take(2048); clearSharedText() } }` logo após a declaração de `draft`.

- [ ] **Step 4: Run** `cd android && ./gradlew :app:testFullDebugUnitTest :app:testDirectDebugUnitTest :app:assembleFullDebug :app:assembleDirectDebug` — Expected: BUILD SUCCESSFUL.

- [ ] **Step 5: Commit** — estes três arquivos já têm mudanças não commitadas da branch; usar `git add -p` e incluir só os trechos desta tarefa.

```bash
git commit -m "fix(android): texto e links compartilhados com o masterSync entram no rascunho da Conversa"
```

### Verificação final (manual, quando o usuário pedir o build)

- No Chrome do Android: Compartilhar → "Abrir no Mac" → Toast "Enviado ao Mac", continua no Chrome, link abre no navegador do Mac com o aviso "Link aberto do celular".
- Com o Mac desconectado: Toast "Abra o masterSync e conecte ao Mac".
- Compartilhar → "masterSync": app abre na Conversa com o link no campo de texto.
