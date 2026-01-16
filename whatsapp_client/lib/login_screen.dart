import 'package:flutter/material.dart';
import 'socket/socket_service.dart';
import 'socket/change_server_dialog.dart';
import 'package:whatsapp_client/components/input_field.dart';
import 'package:whatsapp_client/components/snackbar.dart';

class LogInScreen extends StatefulWidget {
  const LogInScreen({super.key});

  @override
  State<LogInScreen> createState() => _LogInScreenState();
}

class _LogInScreenState extends State<LogInScreen> {

  //Input controller per username e password
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  //Chiave per il form
  final _formKey = GlobalKey<FormState>();

  //Visibilità password
  bool _isPasswordVisible = false;

  //Variabiler per evitare login multipli
  bool _isLoggingIn = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }


  Future<void> _checkSession() async {
    final socketService = SocketService();
    final validSession = await socketService.verifySession();

    if (validSession) {
      Navigator.of(context).pushNamedAndRemoveUntil("home_screen", (route) => false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    if (_isLoggingIn) return;

    if (_formKey.currentState!.validate()) {
      //Inizio login
      setState(() {
        _isLoggingIn = true;
      });
      
      //Si connette al socket
      final socketService = SocketService();

      var response = await socketService.login(
        username: _usernameController.text,
        password: _passwordController.text,
      );

      switch(response) {
        case "success":
          //Login effettuato
          Navigator.of(context).pushNamedAndRemoveUntil("home_screen", (route) => false);
        break;

        case "user_not_found":
          CustomSnackBar.error(context,'Utente non trovato.');
          setState(() {
            _isLoggingIn = false;
          });
        return;

        case "invalid_password":
          CustomSnackBar.error(context,'Password errata.');
          setState(() {
            _isLoggingIn = false;
          });
        return;

        default:
          CustomSnackBar.error(context,'Errore nel login');
          setState(() {
            _isLoggingIn = false;
          });
        return;
      }

      CustomSnackBar.success(context,'Login effettuato. Bentornato!');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color.fromARGB(255, 42, 165, 109),

      body: Stack(
        children: [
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
                      elevation: 8, //Ombra
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      color: Colors.white,
          
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
          
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            //Titolo
                            const Text(
                              'Accedi',
                              style: TextStyle(
                                fontSize: 28,
                                color: Colors.black,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),

                            //Campo Username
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
                            
                            //Campo Password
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
                            
                            const SizedBox(height: 36),
                            
                            //Tasto Registra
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
                              //Effettua la registrazione - Disabilita se già in registrazione
                              onPressed: _isLoggingIn ? null : _handleLogin,
                              child: _isLoggingIn
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Accedi',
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
                                Text("Non hai un account?"),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pushNamed("registration_screen");
                                  },
                                  child: const Text("Registrati"),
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