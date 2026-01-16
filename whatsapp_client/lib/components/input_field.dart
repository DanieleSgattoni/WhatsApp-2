import 'package:flutter/material.dart';

class InputField extends StatefulWidget {
  final TextEditingController controller;
  final String hintText;               //Suggerimento
  final String? labelText;             //Label opzionale
  final IconData? prefixIcon;          //Icona a sinistra
  final Widget? suffixIcon;            //Icona a destra
  final bool showClearButton;          //Mostra pulsante di cancellazione
  final Function(String)? onSubmitted; //Callback per invio
  final Function(String)? onChanged;   //Callback per cambiamento testo
  final VoidCallback? onClear;         //Callback per cancellazione testo
  final TextInputType? keyboardType;   //Tipo di tastiera
  final bool obscureText;              //Nascondi testo (password)
  final int? maxLines;                 //Numero massimo di righe
  final int? maxLength;                //Lunghezza massima del testo
  final bool enabled;                  //Se il campo è abilitato  
  final bool top;
  final bool bottom;  

  final String? Function(String?)? validator; //Validatore

  const InputField({
    Key? key,
    required this.controller,
    this.hintText = '',
    this.labelText,
    this.prefixIcon,
    this.suffixIcon,
    this.showClearButton = true,
    this.onSubmitted,
    this.onChanged,
    this.onClear,
    this.keyboardType,
    this.obscureText = false,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.validator,
    this.top = false,
    this.bottom = false,
  }) : super(key: key);

  @override
  State<InputField> createState() => _InputFieldState();
}


class _InputFieldState extends State<InputField> {
  BorderRadius get _borderRadius => BorderRadius.only(
        topLeft: Radius.circular(widget.bottom ? 0 : 15),
        topRight: Radius.circular(widget.bottom ? 0 : 15),
        bottomLeft: Radius.circular(widget.top ? 0 : 15),
        bottomRight: Radius.circular(widget.top ? 0 : 15),
      );

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      validator: widget.validator,
      decoration: InputDecoration(
        hintText: widget.hintText,
        labelText: widget.labelText,
        
        //Icona a sinistra
        prefixIcon: widget.prefixIcon != null
          ? Icon(widget.prefixIcon, color: Colors.grey[600])
          : null,
        
        //Suffisso personalizzato o pulsante X
        suffixIcon: widget.suffixIcon ?? 
          (widget.showClearButton && widget.controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.grey),
                onPressed: () {
                  setState(() {
                    widget.controller.clear();
                  });
                  widget.onClear?.call();
                },
              )
            : null
          ),
        
        //Bordi arrotondati
        border: OutlineInputBorder(
          borderRadius: _borderRadius,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: _borderRadius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: _borderRadius,
          borderSide: BorderSide.none,
        ),
        errorBorder: OutlineInputBorder( //Bordo rosso per errori
          borderRadius: _borderRadius,
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder( //Bordo rosso per errori quando in focus
          borderRadius: _borderRadius,
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        
        //Sfondo
        filled: true,
        fillColor: const Color.fromARGB(255, 246, 246, 246),
        
        //Padding interno
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        
        //Nasconde il contatore caratteri
        counterText: '',
      ),
      
      onFieldSubmitted: widget.onSubmitted,
      
      onChanged: (value) {
        setState(() {}); //Aggiorna per mostrare/nascondere pulsante X
        widget.onChanged?.call(value);
      },
    );
  }
}