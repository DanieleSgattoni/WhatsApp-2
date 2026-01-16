import 'dart:math';
import 'conversion.dart'; //Utility per la conversione BigInt <-> byte

final _secureRandom = Random.secure();

/// Genera un BigInt casuale di una certa lunghezza in bit
/// 
/// Viene generata una lista di byte casuali e convertita in BigInt
/// Dopo viene impostato il bit più significativo ad 1 per garantire la lunghezza
BigInt randomBigInt(int bitLength) {
  final bytes = (bitLength + 7) ~/ 8; //Ottiene il numero di byte necessari

  final b = List<int>.generate(bytes, (_) => _secureRandom.nextInt(256)); //Genera una lista di byte casuali

  b[0] |= 0x80; //Imposta il bit più significativo ad 1
  return bytesToBigInt(b);
}

//Verifica se un numero è primo usando il test di Fermat
bool probablePrime(BigInt n, int k) {
  if (n == BigInt.two) return true;
  if (n < BigInt.two || n.isEven) return false;

  for (int i = 0; i < k; i++) {
    BigInt a;
    do {
      a = randomBigInt(n.bitLength) % (n - BigInt.from(3)) + BigInt.from(2);
    } while (a < BigInt.two || a >= n - BigInt.one);

    if (modPow(a, n - BigInt.one, n) != BigInt.one) {
      return false;
    }
  }
  return true;
}

/// Genera un numero primo di bits bit
BigInt generatePrime(int bits) {
  while (true) {
    BigInt p = randomBigInt(bits);
    if (p.isEven) p += BigInt.one;
    if (probablePrime(p, 10)) return p;
  }
}

/// Inverso modulo usando l'algoritmo di Euclide
BigInt _egcd(BigInt a, BigInt b, List<BigInt> out) {
  if (b == BigInt.zero) {
    out[0] = BigInt.one;
    out[1] = BigInt.zero;
    return a;
  }
  final res = [BigInt.zero, BigInt.zero];
  BigInt g = _egcd(b, a % b, res);
  out[0] = res[1];
  out[1] = res[0] - (a ~/ b) * res[1];
  return g;
}

BigInt modInverse(BigInt a, BigInt m) {
  final out = [BigInt.zero, BigInt.zero];
  BigInt g = _egcd(a, m, out);
  if (g != BigInt.one) throw Exception('No modular inverse');
  BigInt x = out[0] % m;
  if (x < BigInt.zero) x += m;
  return x;
}