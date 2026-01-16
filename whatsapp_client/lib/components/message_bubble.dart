import 'package:flutter/material.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key, 
    required this.isSentByMe, 
    required this.message,
    required this.timestamp,
    required this.read,
  });

  final bool isSentByMe;
  final String message;
  final DateTime timestamp;
  final int read;

  /// Formatta il timestamp in una stringa leggibile
  String _formatTime(DateTime? timestamp) {
    if (timestamp == null) return '';
    return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isSentByMe
        ? Alignment.centerRight //Allinea a destra se inviato da me
        : Alignment.centerLeft, //Altrimenti a sinistra

      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),

        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),

        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),

        decoration: BoxDecoration(
          color: isSentByMe
            ? const Color.fromARGB(255, 42, 165, 109) //Colore verde per i messaggi inviati
            : Colors.white,     //Colore bianco per i messaggi ricevuti

          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),  //Angolo in alto a sinistra arrotondato
            topRight: const Radius.circular(12), //Angolo in alto a destra arrotondato

            bottomLeft: isSentByMe
              ? const Radius.circular(12)  //Angolo in basso a sinistra arrotondato se inviato da me
              : const Radius.circular(2),  //Altrimenti non arrotondato
            bottomRight: isSentByMe
              ? const Radius.circular(2)   //Angolo in basso a destra non arrotondato se inviato da me
              : const Radius.circular(12), //Altrimenti arrotondato
          ),
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,

          children: [
            Text(
              message,
              style: TextStyle(
                fontSize: 15,
                color: isSentByMe ? Colors.white : Colors.black87,
              ),
            ),

            const SizedBox(height: 4),

            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTime(timestamp),
                  style: TextStyle(
                    fontSize: 11,
                    color: isSentByMe ? Colors.white70 : Colors.grey[700],
                  ),
                ),

                const SizedBox(width: 4),

                if (isSentByMe)
                  Icon(
                    read == 1
                      ? Icons.done_all //Doppia spunta blu se letto
                      : Icons.done,     //Singola spunta grigia se non letto

                    size: 16,
                    color: read == 1
                      ? Color.fromARGB(255, 94, 207, 255) //Blu se letto
                      : Colors.white70, //Grigio se non letto
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}