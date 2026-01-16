# WhatsApp Clone

Un'applicazione di messaggistica istantanea completa con crittografia end-to-end, sviluppata con Flutter (client) e Dart (server).

## 📋 Indice

- [Panoramica](#panoramica)
- [Architettura del Sistema](#architettura-del-sistema)
- [WhatsApp Server](#whatsapp-server)
- [WhatsApp Client](#whatsapp-client)
- [Sicurezza](#sicurezza)
- [Requisiti](#requisiti)
- [Installazione](#installazione)
- [Avvio del Sistema](#avvio-del-sistema)
- [Struttura del Progetto](#struttura-del-progetto)

## 🎯 Panoramica

Questo progetto implementa un sistema di messaggistica sicuro e completo composto da:

- **Server**: Applicazione Dart che gestisce connessioni, autenticazione utenti, database e routing dei messaggi
- **Client**: Applicazione Flutter multi-piattaforma con interfaccia utente moderna e funzionalità complete di chat

### Caratteristiche Principali

- Crittografia RSA per lo scambio sicuro delle chiavi
- Autenticazione utenti con password crittografate (bcrypt)
- Messaggistica in tempo reale tramite socket TCP
- Supporto per chat individuali e di gruppo
- Condivisione di immagini con compressione
- Gestione sessioni persistenti
- Database locale (SQLite) su client e server
- Archiviazione sicura delle credenziali
- Immagini profilo personalizzate

## 🏗️ Architettura del Sistema

```
┌─────────────────┐         Socket TCP            ┌─────────────────┐
│                 │◄─────────────────────────────►│                 │
│  Flutter Client │      (Crittografia RSA)       │   Dart Server   │
│                 │                               │                 │
└────────┬────────┘                               └────────┬────────┘
         │                                                 │
         │                                                 │
    ┌────▼────┐                                       ┌────▼────┐
    │ SQLite  │                                       │ SQLite  │
    │ (Local) │                                       │(Central)│
    └─────────┘                                       └─────────┘
```

## 🖥️ WhatsApp Server

### Descrizione

Il server è un'applicazione Dart a riga di comando che gestisce tutte le operazioni backend del sistema di messaggistica.

### Funzionalità

#### Gestione Connessioni
- Server socket su porta 1234
- Gestione concorrente di più client
- Protocollo di comunicazione basato su JSON
- Buffer per gestione messaggi frammentati

#### Autenticazione e Sicurezza
- Registrazione nuovi utenti
- Login con verifica password (bcrypt)
- Generazione e gestione token di sessione
- Chiavi RSA (512-bit) per crittografia
- Scambio sicuro delle chiavi pubbliche

#### Database (SQLite)
Tre tabelle principali:
- **users**: Gestione utenti (username, password hash, immagine profilo)
- **sessions**: Token di sessione attivi
- **groups**: Informazioni sui gruppi (nome, creatore, membri)

#### Gestione Messaggi
- Routing messaggi tra utenti
- Supporto per messaggi di gruppo
- Gestione stato online/offline
- Notifiche in tempo reale

#### File Management
- Archiviazione immagini profilo in `profile_pictures/`
- Gestione upload/download immagini

### Componenti Principali

- **whatsapp_server.dart**: Entry point, inizializzazione server
- **client_handler.dart**: Gestione connessioni e richieste client
- **db.dart**: Interfaccia database SQLite
- **rsa.dart**: Implementazione crittografia RSA
- **password_handler.dart**: Hashing password con bcrypt
- **session_manager.dart**: Gestione token e sessioni utente
- **prime_numbers_generation.dart**: Generazione numeri primi per RSA

### Protocollo di Comunicazione

Il server gestisce diversi tipi di richieste JSON:
- `pub_key`: Invio chiave pubblica
- `register`: Registrazione nuovo utente
- `login`: Autenticazione utente
- `logout`: Disconnessione
- `send_message`: Invio messaggio
- `get_contacts`: Recupero lista contatti
- `get_chat_history`: Recupero storico chat
- `create_group`: Creazione gruppo
- `upload_profile_picture`: Upload immagine profilo
- E molte altre...

## 📱 WhatsApp Client

### Descrizione

Il client è un'applicazione Flutter multi-piattaforma (Android, iOS, Web, Desktop) con un'interfaccia utente moderna e intuitiva.

### Funzionalità

#### Interfaccia Utente
- **Splash Screen**: Schermata di caricamento iniziale
- **Login/Registrazione**: Autenticazione utente
- **Home Screen**: Lista chat e contatti
- **Chat Screen**: Interfaccia messaggistica
- **Group Creation**: Creazione gruppi
- **User Info**: Profilo utente
- **Search**: Ricerca contatti e messaggi

#### Gestione Dati
- Database locale SQLite per cache messaggi
- Archiviazione sicura credenziali (flutter_secure_storage)
- Cache immagini profilo
- Persistenza sessione

#### Comunicazione
- Connessione socket TCP persistente
- Riconnessione automatica in caso di errore
- Gestione code messaggi
- Notifiche aggiornamenti in tempo reale

#### Media
- Selezione immagini da galleria/fotocamera (image_picker)
- Compressione automatica immagini (flutter_image_compress)
- Visualizzazione immagini profilo

### Struttura Client

#### Schermate Principali
- `splash_screen.dart`: Caricamento e verifica sessione
- `login_screen.dart`: Autenticazione
- `registration_screen.dart`: Registrazione nuovo utente
- `home_screen.dart`: Lista chat e contatti
- `chat.dart`: Interfaccia chat
- `group_creation_screen.dart`: Creazione gruppi
- `userinfo_screen.dart`: Informazioni profilo
- `search_screen.dart`: Ricerca

#### Moduli Core
- **socket/**: Gestione connessione e comunicazione server
  - `socket_service.dart`: Servizio principale socket
  - `session_manager.dart`: Gestione sessioni
- **database/**: Database locale SQLite
  - `db.dart`: Interfaccia database
- **crypto/**: Crittografia e sicurezza
  - `rsa.dart`: Implementazione RSA
  - `key_manager.dart`: Gestione chiavi
  - `image_utils.dart`: Utilities immagini
- **cache/**: Cache dati
  - `pfp_cache.dart`: Cache immagini profilo
- **components/**: Componenti UI riutilizzabili
  - `snackbar.dart`: Notifiche

## 🔒 Sicurezza

### Crittografia
- **RSA**: Scambio sicuro delle chiavi tra client e server
- **bcrypt**: Hashing password sul server
- **Secure Storage**: Archiviazione sicura credenziali su client

### Gestione Sessioni
- Token di sessione univoci
- Validazione token ad ogni richiesta
- Timeout sessione automatico
- Disconnessione sicura

### Best Practices
- Password mai salvate in chiaro
- Comunicazioni crittografate
- Validazione input utente
- Gestione errori sicura

## 📦 Requisiti

### Server
- Dart SDK ^3.9.2
- SQLite3

### Client
- Flutter SDK ^3.9.2
- Android Studio / Xcode (per build mobile)
- Chrome (per build web)

### Dipendenze Server
```yaml
dependencies:
  bcrypt: ^1.1.3
  path: ^1.9.0
  sqlite3: ^2.9.4
```

### Dipendenze Client
```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  flutter_secure_storage: ^9.2.4
  sqflite: ^2.4.2
  image_picker: ^1.2.1
  flutter_image_compress: ^2.4.0
  path_provider: ^2.1.5
```

## 🚀 Installazione

### 1. Clona il Repository
```bash
git clone <repository-url>
cd whatsapp_clone
```

### 2. Installa Dipendenze Server
```bash
cd whatsapp_server
dart pub get
```

### 3. Installa Dipendenze Client
```bash
cd whatsapp_client
flutter pub get
```

## ▶️ Avvio del Sistema

### Avvio Server

```bash
cd whatsapp_server
dart run bin/whatsapp_server.dart
```

Il server sarà in ascolto su:
- **Indirizzo**: 0.0.0.0
- **Porta**: 1234

### Avvio Client

#### Android/iOS
```bash
cd whatsapp_client
flutter run
```

#### Web
```bash
cd whatsapp_client
flutter run -d chrome
```

#### Desktop (Windows/Linux/macOS)
```bash
cd whatsapp_client
flutter run -d windows  # o linux, macos
```

### Configurazione Connessione

Nel file `socket_service.dart`, modifica l'indirizzo IP del server:

```dart
String host = "10.0.2.2";  // Per emulatore Android
// String host = "192.168.x.x";  // Per dispositivi fisici sulla rete
int port = 1234;
```

## 📁 Struttura del Progetto

```
whatsapp_clone/
├── whatsapp_server/           # Backend Dart
│   ├── bin/
│   │   └── whatsapp_server.dart    # Entry point server
│   ├── lib/
│   │   ├── client_handler.dart     # Gestione client
│   │   ├── db.dart                 # Database
│   │   ├── rsa.dart                # Crittografia
│   │   ├── password_handler.dart   # Hashing password
│   │   ├── session_manager.dart    # Gestione sessioni
│   │   └── prime_numbers_generation.dart
│   ├── profile_pictures/           # Immagini profilo
│   └── pubspec.yaml
│
└── whatsapp_client/           # Frontend Flutter
    ├── lib/
    │   ├── main.dart              # Entry point app
    │   ├── splash_screen.dart     # Schermata iniziale
    │   ├── login_screen.dart      # Login
    │   ├── registration_screen.dart
    │   ├── home_screen.dart       # Home
    │   ├── chat.dart              # Chat
    │   ├── socket/                # Gestione socket
    │   ├── database/              # DB locale
    │   ├── crypto/                # Crittografia
    │   ├── cache/                 # Cache
    │   └── components/            # UI components
    ├── android/                   # Build Android
    ├── ios/                       # Build iOS
    ├── web/                       # Build Web
    └── pubspec.yaml
```

## 🔧 Comandi Utili

### Server
```bash
# Avvia server
dart run bin/whatsapp_server.dart

# Analizza codice
dart analyze

# Esegui test
dart test
```

### Client
```bash
# Avvia app
flutter run

# Build APK Android
flutter build apk

# Build iOS
flutter build ios

# Build Web
flutter build web

# Analizza codice
flutter analyze

# Pulisci build
flutter clean
```

## 📝 Note

- Il server usa chiavi RSA da 512-bit
- Il database viene creato automaticamente al primo avvio
- Le immagini profilo sono salvate in `whatsapp_server/profile_pictures/`
- Il client mantiene una cache locale dei messaggi per migliorare le performance

## 🐛 Troubleshooting

### Problema: Client non si connette al server
- Verifica che il server sia avviato
- Verifica firewall e porte aperte

### Problema: Errore di autenticazione
- Elimina il database server e client per ripartire da zero
- Verifica che le password siano gestite correttamente

### Problema: Immagini non vengono caricate
- Verifica permessi storage sul dispositivo
- Controlla che la cartella `profile_pictures/` esista sul server

## 👥 Autore

Progetto sviluppato come applicazione di messaggistica completa con focus su sicurezza e performance.

## 📄 Licenza

Questo progetto è disponibile per uso educativo e dimostrativo.

---

**Data ultimo aggiornamento**: Gennaio 2026
