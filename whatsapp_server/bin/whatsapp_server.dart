import 'dart:io';
import 'package:whatsapp_server/client_handler.dart';
import 'package:whatsapp_server/db.dart';
import 'package:whatsapp_server/rsa.dart';

const int rsaBits = 512; //Dimensione della chiave RSA

//Indirizzo e porta del server
final String host = InternetAddress.anyIPv4.address; //0.0.0.0
const int port = 1234;

Future<void> main() async {
  print("\n──────────────────────────────────────────────");
  print("[SERVER] Preparazione del server in corso...");
  
  DatabaseHelper.database; //Inizializza il database
  DatabaseHelper.printAllUsers();
  DatabaseHelper.printAllSessions();
  
  //Genera le chiavi RSA
  print("[SERVER] Generazione chiave RSA del server ($rsaBits bit)...");
  final rsa = RSA.generateKeyPair(rsaBits);
  
  //Avvia il server socket
  final server = await ServerSocket.bind(host, port);

  print("[SERVER] Inizializzazione completata. Server in ascolto.");
  print("[SERVER] Indirizzo: $host");
  print("[SERVER] Porta: $port");
  print("[SERVER] In attesa di connessioni...");

  //Ascolta per le connessioni
  server.listen((Socket client) {
    print("[SERVER] Nuova connessione da ${client.remoteAddress.address}:${client.remotePort}");
    
    ClientHandler(client, rsa).start(); //Quando si connette passa la gestione all'handler
  });

  //Gestione chiusura server con segnale di interruzione
  ProcessSignal.sigint.watch().listen((_) {
    print('\n[SERVER] Arresto in corso...');
    DatabaseHelper.close();
    exit(0);
  });
}