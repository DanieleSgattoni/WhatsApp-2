import 'dart:convert';
import 'dart:io';
import 'package:whatsapp_server/prime_numbers_generation.dart';
import 'package:whatsapp_server/conversion.dart';

/// Generazione chiavi per RSA
class RSA {
  final BigInt n; //p*q
  final BigInt? e; //Coprimo di φ(n)
  final BigInt? d; //inverso modulare di e mod φ(n)

  //Sia chiave pubblica che privata
  RSA.keypair({required this.n, required this.e, this.d});

  //Solo chiave pubblica (server)
  RSA.publicKey({required this.n, required this.e}) : d = null;

  //Solo chiave privata
  RSA.privateKey({required this.n, required this.d}) : e = null;

  /// Genera una coppia di chiavi RSA di [bits] bit
  static RSA generateKeyPair(int bits) {
    while (true) {
      try {
        stdout.write("[RSA] Generazione di p...");
        final p = generatePrime(bits ~/ 2); //Genera primo p
        stdout.write(" fatto\n");

        stdout.write("[RSA] Generazione di q...");
        final q = generatePrime(bits ~/ 2); //Genera primo q
        stdout.write(" fatto\n");
        final n = p * q; //Calcola n = p * q
        
        stdout.write("[RSA] Calcolo di φ(n)...");
        final phi = (p - BigInt.one) * (q - BigInt.one);
        stdout.write(" fatto\n");

        final e = BigInt.from(65537); //Standard per cifratura veloce

        //Controllo di coprimità di e e φ(n)
        stdout.write("[RSA] Verifica coprimità di e e φ(n)...");
        if (phi.gcd(e) != BigInt.one) {
          print("[RSA] e e φ(n) non sono coprimi, è necessario rigenerare p e q.");
          continue; //Rigenera p e q
        }

        stdout.write(" verificata\n");
        
        stdout.write("[RSA] Calcolo di d (inverso modulare)...");
        final d = modInverse(e, phi);
        stdout.write(" fatto\n");
        
        print("[RSA] Chiavi generate correttamente. n=${n.bitLength} bit");
        return RSA.keypair(n: n, e: e, d: d);
        
      } 
      catch (e) {
        print("[RSA] Errore durante la generazione: $e");
        print("[RSA] Nuovo tentativo");
        continue;
      }
    }
  }

  /// Cifra un messaggio con la chiave pubblica
  String encryptWithPublicKey(String msg) {
    if (e == null) {
      throw Exception('[RSA] Chiave pubblica non disponibile per la cifratura');
    }
    return _encrypt(msg, e!);
  }

  /// Cifra un messaggio con la chiave privata
  String encryptWithPrivateKey(String msg) {
    if (d == null) {
      throw Exception('[RSA] Chiave privata non disponibile per la cifratura');
    }
    return _encrypt(msg, d!);
  }

  /// Decifra un messaggio con la chiave pubblica
  String decryptWithPublicKey(String encryptedMsg) {
    if (e == null) {
      throw Exception('[RSA] Chiave pubblica non disponibile per la decifratura');
    }
    return _decrypt(encryptedMsg, e!);
  }

  /// Decifra un messaggio con la chiave privata
  String decryptWithPrivateKey(String encryptedMsg) {
    if (d == null) {
      throw Exception('[RSA] Chiave privata non disponibile per la decifratura');
    }
    return _decrypt(encryptedMsg, d!);
  }


  /// Cifra a blocchi il messaggio usando come chiave d o e 
  String _encrypt(String msg, BigInt key) {
    final msgBytes = utf8.encode(msg);        //Converte il messaggio in byte
    final blockSize = (n.bitLength ~/ 8) - 1; //Calcola la dimensione del blocco
    final encryptedBlocks = <String>[];       //Lista per i blocchi cifrati

    for (int i=0; i < msgBytes.length; i += blockSize) {
      //Calcola la fine del blocco
      final end = (i + blockSize < msgBytes.length)
        ? i + blockSize     //Se entra un blocco completo
        : msgBytes.length;  //Se è l'ultimo blocco (solitamente più piccolo per overflow)

      //Estrae il blocco di byte
      final block = msgBytes.sublist(i, end);

      //Converte il blocco di byte in BigInt
      final m = bytesToBigInt(block);

      //Verifica che il numero sia valido per RSA
      if (m >= n) throw Exception('Blocco troppo grande per la chiave RSA');
      
      //Cifra il blocco con la formula c = m^key mod n
      final c = modPow(m, key, n);

      //Aggiunge il blocco cifrato alla lista dei blocchi cifrati
      encryptedBlocks.add(c.toRadixString(16)); //in hex
    }
    //Unisce i blocchi cifrati con un separatore
    return encryptedBlocks.join(':');
  }

  String _decrypt(String encryptedMsg, BigInt key) {
    //Splitta i blocchi cifrati
    final encryptedBlocks = encryptedMsg.split(':');
    final decryptedBytes = <int>[];

    //Decifra ogni blocco
    for (var blockHex in encryptedBlocks) {
      //Converte il blocco cifrato da esadecimale a BigInt
      final c = BigInt.parse(blockHex, radix: 16);

      //Decifra il blocco con la formula m = c^d mod n
      final m = modPow(c, key, n);

      //Converte il BigInt decifrato in byte
      final blockBytes = bigIntToBytes(m);

      //Aggiunge i byte decifrati alla lista
      decryptedBytes.addAll(blockBytes);
    }
    //Ritorna il messaggio decifrato come stringa
    return utf8.decode(decryptedBytes);
  }
}