import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:whatsapp_client/crypto/rsa.dart';

class KeyManager {
  static const _storage = FlutterSecureStorage();

  ///Genera una chiave RSA per il client e la salva in SharedPreferences
  static Future<RSA> generateAndSaveKey() async {
    //Genera chiave RSA 512 bits
    final RSA rsaClientKey = RSA.generateKey(512);

    //Salva la chiave privata in SharedPreferences
    await _storage.write(key: 'client_key_n', value: rsaClientKey.n.toString());
    await _storage.write(key: 'client_key_d', value: rsaClientKey.d.toString());
    await _storage.write(key: 'client_key_e', value: rsaClientKey.e.toString());
    
    return rsaClientKey;
  }

  /// Carica le chiavi salvate
  static Future<RSA?> loadKeys() async {
    //Ottiene i valori da SharedPreferences
    final n = await _storage.read(key: 'client_key_n');
    final d = await _storage.read(key: 'client_key_d');
    final e = await _storage.read(key: 'client_key_e');
    
    //Controlla se le chiavi esistono
    if (n == null || d == null || e == null) {
      return null; //Chiavi non esistono
    }

    //Se esistono ritorna la chiave
    return RSA.keypair(
      n: BigInt.parse(n),
      d: BigInt.parse(d),
      e: BigInt.parse(e),
    );
  }

  /// Carica le chiavi se esistono o le genera se no
  static Future<RSA> getOrCreateKeys() async {
    //Prova a caricare la chiave
    var keys = await loadKeys();
    
    //Se non esiste la genera
    return keys ??= await generateAndSaveKey();
  }
}