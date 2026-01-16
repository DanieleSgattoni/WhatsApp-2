import 'package:flutter/material.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:whatsapp_client/components/snackbar.dart';
import 'package:whatsapp_client/components/input_field.dart';

class ChangeServerDialog {
  static void show(BuildContext context, bool connectOnSave) {
    final TextEditingController ipController = TextEditingController();
    final TextEditingController portController = TextEditingController();
    final socketService = SocketService();
    
    // Mostra IP e porta correnti
    ipController.text = socketService.host;
    portController.text = socketService.port.toString();
    
    showDialog(
      context: context,
      builder: (context) => _ChangeServerDialogContent(
        ipController: ipController,
        portController: portController,
        connectOnSave: connectOnSave,
      ),
    );
  }
}

class _ChangeServerDialogContent extends StatefulWidget {
  final TextEditingController ipController;
  final TextEditingController portController;
  final bool connectOnSave;

  const _ChangeServerDialogContent({
    required this.ipController,
    required this.portController,
    required this.connectOnSave,
  });

  @override
  State<_ChangeServerDialogContent> createState() => _ChangeServerDialogContentState();
}

class _ChangeServerDialogContentState extends State<_ChangeServerDialogContent> {
  bool _isConnecting = false;
  static const _storage = FlutterSecureStorage();
  SocketService get socketService => SocketService();

  Future<void> _saveServerConfig(String ip, int port) async {
    await _storage.write(key: 'server_ip', value: ip);
    await _storage.write(key: 'server_port', value: port.toString());
  }

  Future<void> _connectToServer() async {
    final newIp = widget.ipController.text.trim();
    final newPortText = widget.portController.text.trim();
    
    //Validazione ip
    if (newIp.isEmpty) {
      CustomSnackBar.error(context,'Inserisci un indirizzo IP valido');
      return;
    }
    
    final newPort = int.tryParse(newPortText);
    if (newPort == null || newPort < 1 || newPort > 65535) {
      CustomSnackBar.error(context,'Inserisci una porta valida (1-65535)');
      return;
    }

    if (!widget.connectOnSave) {
      //Solo salva la configurazione senza connettersi
      await _saveServerConfig(newIp, newPort);
      Navigator.pop(context);
      return;
    }

    //Inizia connessione
    setState(() {
      _isConnecting = true;
    });

    try {
      //Aggiorna la configurazione
      await _saveServerConfig(newIp, newPort);
      socketService.setHost(newIp);
      socketService.setPort(newPort);

      //Disconnette il vecchio host
      socketService.disconnect();
      
      //Prova a connettersi al nuovo ip
      await socketService.connect(timeout: const Duration(seconds: 5));
      
      //Se va a buon fine
      if (mounted) {
        Navigator.pop(context);
        
        CustomSnackBar.success(context,'Connesso a $newIp:$newPort');

        //Salva la nuova configurazione
        await _saveServerConfig(newIp, newPort);
      }
    } catch (e) {
      //Errore di connessione
      setState(() {
        _isConnecting = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossibile connettersi: $e'),
            backgroundColor: const Color.fromARGB(255, 244, 67, 54),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Riprova',
              textColor: Colors.white,
              onPressed: _connectToServer,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Row(
        children: [
          Icon(Icons.dns, color: Color.fromARGB(255, 42, 165, 109)),
          SizedBox(width: 12),
          Text('Configurazione'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          //Campo IP
          InputField(
            controller: widget.ipController,
            labelText: 'Indirizzo IP',
            hintText: '192.168.1.100',
            prefixIcon: Icons.computer,
            enabled: !_isConnecting,
            showClearButton: false,
            keyboardType: TextInputType.text,
          ),
          
          const SizedBox(height: 16),
          
          //Campo Porta
          InputField(
            controller: widget.portController,
            labelText: 'Porta',
            hintText: '1234',
            prefixIcon: Icons.settings_ethernet,
            enabled: !_isConnecting,
            showClearButton: false,
            keyboardType: TextInputType.number,
          ),
        ],
      ),
      actions: [
        // Pulsante Annulla
        TextButton(
          onPressed: _isConnecting ? null : () => Navigator.pop(context),
          child: Text(
            'Annulla',
            style: TextStyle(color: Colors.grey[700]),
          ),
        ),
        
        // Pulsante Connetti
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Color.fromARGB(255, 42, 165, 109),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: _isConnecting ? null : _connectToServer,
          child: _isConnecting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : widget.connectOnSave
                  ? const Text('Connetti')
                  : const Text('Salva')
        ),
      ],
    );
  }

  @override
  void dispose() {
    widget.ipController.dispose();
    widget.portController.dispose();
    super.dispose();
  }
}