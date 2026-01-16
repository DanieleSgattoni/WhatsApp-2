import 'package:flutter/material.dart';
import 'socket/socket_service.dart';
import 'socket/change_server_dialog.dart';
import 'package:whatsapp_client/components/input_field.dart';
import 'package:whatsapp_client/components/snackbar.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {

  //Input controller per username e password
  final TextEditingController _nomecognomeController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmpasswordController = TextEditingController();

  //Chiave per il form
  final _formKey = GlobalKey<FormState>();

  //Visibilità password
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  
  //Variabile per evitare registrazioni multiple
  bool _isRegistering = false;

  @override
  void dispose() {
    _nomecognomeController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmpasswordController.dispose();
    super.dispose();
  }

  void _handleRegistration() async {
    //Prevenzione click multipli
    if (_isRegistering) return;
    
    if (_formKey.currentState!.validate()) {
      //Inizio registrazione
      setState(() {
        _isRegistering = true;
      });

      final socketService = SocketService();
      
      //Verifica che il socket sia connesso
      if (socketService.socket == null) {
        await socketService.connect();
      }
      
      var response = await socketService.register(
        fullName: _nomecognomeController.text,
        username: _usernameController.text,
        password: _passwordController.text,
      );
      if (response) {
        //Registrazione avvenuta con successo
        CustomSnackBar.success(context,'Registrazione avvenuta con successo! Effettua il login.');

        //Naviga alla schermata di login
        Navigator.of(context).pushNamed("login_screen");
      } 
      
      else {
        //Errore nella registrazione
        CustomSnackBar.error(context,'Errore durante la registrazione.');
      }
      setState(() {
        _isRegistering = false;
      });
    }
  }

    @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromARGB(255, 42, 165, 109),

      body: Stack(
        children: [
          // Contenuto principale
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),

              //Form di login
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    //Logo
                    Column(
                      children: [
                        Icon(
                          Icons.message_rounded,
                          size: 80,
                          color: Colors.white,
                        ),
                        
                        const SizedBox(height: 16),
                        
                        //Titolo
                        const Text(
                          'WhatsApp 2',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),   
                        ),

                        const SizedBox(height: 48),
                      ],
                    ),
                    
                    //Card con form
                    Card(
                      elevation: 8,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),

                      child: Padding(
                        padding: const EdgeInsets.all(24.0),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Registrati',
                              style: TextStyle(
                                fontSize: 28,
                                color: Colors.black,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),

                            InputField(
                              controller: _nomecognomeController,
                              labelText: 'Nome e Cognome',
                              prefixIcon: Icons.person,
                              showClearButton: false,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Inserisci un nome valido';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 20),

                            InputField(
                              controller: _usernameController,
                              labelText: 'Username',
                              prefixIcon: Icons.alternate_email,
                              showClearButton: false,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Inserisci un username';
                                }
                                if (value.length < 3) {
                                  return 'Username troppo corto (Min 3 caratteri)';
                                }
                                if (value.length > 20) {
                                  return 'Username troppo lungo (Max 20 caratteri)';
                                }
                                return null;
                              },
                            ),
                            
                            const SizedBox(height: 20),
                            
                            InputField(
                              controller: _passwordController,
                              labelText: 'Password',
                              prefixIcon: Icons.lock,
                              obscureText: !_isPasswordVisible,
                              showClearButton: false,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _isPasswordVisible 
                                    ? Icons.visibility 
                                    : Icons.visibility_off,
                                  color: Colors.grey[600],
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isPasswordVisible = !_isPasswordVisible;
                                  });
                                },
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Inserisci una password';
                                }
                                if (value.length < 6) {
                                  return 'Password troppo corta (min 6 caratteri)';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 20),

                            InputField(
                              controller: _confirmpasswordController,
                              labelText: 'Conferma Password',
                              prefixIcon: Icons.lock,
                              obscureText: !_isConfirmPasswordVisible,
                              showClearButton: false,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _isConfirmPasswordVisible 
                                    ? Icons.visibility 
                                    : Icons.visibility_off,
                                  color: Colors.grey[600],
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                                  });
                                },
                              ),
                              validator: (value) {
                                if (value != _passwordController.text) {
                                  return 'Le password non corrispondono';
                                }
                                return null;
                              },
                            ),
                            
                            const SizedBox(height: 36),
                            
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Color.fromARGB(255, 42, 165, 109),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                              onPressed: _isRegistering ? null : _handleRegistration,
                              child: _isRegistering
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Registrati',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                            ),
                            
                            const SizedBox(height: 16),
                            
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text("Hai già un account?"),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pushNamed("login_screen");
                                  },
                                  child: const Text("Accedi"),
                                ),
                              ],
                            )
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          //Pulsante impostazioni in alto a destra
          Positioned(
            top: 40,
            right: 16,
            child: IconButton(
              icon: const Icon(Icons.settings, color: Colors.white, size: 28),
              onPressed: () => ChangeServerDialog.show(context, true),
            ),
          ),
        ],
      ),
    );
  }
}