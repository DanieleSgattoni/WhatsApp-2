import 'package:flutter/material.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'package:whatsapp_client/crypto/key_manager.dart';
import 'package:whatsapp_client/socket/change_server_dialog.dart';
import 'package:whatsapp_client/components/snackbar.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool errorOccurred = false;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      //Si connette al server
      final socketService = SocketService();
      await socketService.connect();
      
      //Verifica se esiste una sessione salvata
      final hasValidSession = await socketService.verifySession();
      
      //Piccolo delay per mostrare lo splash
      //await Future.delayed(const Duration(seconds: 1));
      
      if (mounted) {
        if (hasValidSession) {
          //Se sessione valida va alla home
          //final clientKeys = await KeyManager.loadKeys();
          //socketService.saveClientKey(clientKeys!);
          Navigator.of(context).pushReplacementNamed('home_screen');
        } 
        else {
          //Invia la chiave pubblica del client al server
          final clientKeys = await KeyManager.generateAndSaveKey();
          await socketService.sendClientPublicKey(clientKeys);

          //Se nessuna sessione va al login
          Navigator.of(context).pushReplacementNamed('login_screen');
        }
      }
    } catch (e) {
      //In caso di errore, vai comunque al login
      if (mounted) {
        //Navigator.of(context).pushReplacementNamed('login_screen');
        
        CustomSnackBar.error(context,'Errore di connessione al server: $e');

        setState(() {
          errorOccurred = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromARGB(255, 42, 165, 109),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            Icon(
              Icons.message_rounded,
              size: 100,
              color: Colors.white,
            ),
            
            const SizedBox(height: 24),
            
            // Titolo
            const Text(
              'WhatsApp 2',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            
            const SizedBox(height: 48),
            
            errorOccurred
              ? Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error,
                          color: Colors.white70,
                        ),

                        const SizedBox(width: 4),

                        const Text(
                          'Impossibile connettersi al server.',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16),
                    
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          errorOccurred = false;
                        });
                        _initializeApp();
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.refresh),
                          SizedBox(width: 8),
                          Text('Riprova'),
                        ],
                      ),
                    ),

                    SizedBox(height: 8),

                    TextButton(
                      onPressed: () => ChangeServerDialog.show(context, false),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.settings, color: Colors.white70,),
                          SizedBox(width: 8),
                          Text("Controlla impostazioni di connessione", style: TextStyle(color: Colors.white70),),
                        ],
                      ),
                    ),

                    SizedBox(height: 8),

                    TextButton(
                      onPressed: () => Navigator.of(context).pushReplacementNamed('home_screen'),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.chat, color: Colors.white70,),
                          SizedBox(width: 8),
                          Text("Visualizza le chat salvate", style: TextStyle(color: Colors.white70),),
                        ],
                      ),
                    )
                  ],
                )

              : Column(
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  //Testo di caricamento
                  const Text(
                    'Inizializzazione...',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}