//Converte una lista di byte in un BigInt
BigInt bytesToBigInt(List<int> bytes) {
  if (bytes.isEmpty) return BigInt.zero; //Se la lista è vuota ritorna zero

  return BigInt.parse(
    bytes.map((b) => b //Mappa ogni byte in una stringa esadecimale
    .toRadixString(16) //Converte il byte in esadecimale
    .padLeft(2, '0'))  //Aggiunge uno zero a sinistra se necessario
    .join(),           //Unisce tutte le stringhe in una sola
    radix: 16          //Specifica che la base è 16 (esadecimale)
  );
}

/// Converte un BigInt in una lista di byte
List<int> bigIntToBytes(BigInt number) {
  if (number == BigInt.zero) return [0];
  
  final bytes = <int>[];
  
  // Estrai byte da destra a sinistra
  while (number > BigInt.zero) {
    bytes.add((number & BigInt.from(0xff)).toInt());
    number = number >> 8;
  }
  
  // Inverti perché li abbiamo estratti al contrario
  return bytes.reversed.toList();
}

BigInt modPow(BigInt base, BigInt exp, BigInt mod) {
  BigInt result = BigInt.one; //Inizializza il risultato a 1
  base = base % mod;          //Riduce la base modulo mod
  
  while (exp > BigInt.zero) {
    if ((exp & BigInt.one) == BigInt.one) {
      result = (result * base) % mod;
    }
    exp = exp >> 1;
    base = (base * base) % mod;
  }
  return result;
}
