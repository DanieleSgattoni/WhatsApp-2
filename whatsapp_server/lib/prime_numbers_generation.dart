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

//Verifica se un numero è primo usando il test di Miller-Rabin
bool probablePrime(BigInt n, int k) {
  if (n == BigInt.two) return true;             //2 è primo
  if (n < BigInt.two || n.isEven) return false; //Numeri minori di 2 o pari non sono primi

  BigInt d = n - BigInt.one;
  int s = 0;

  //Divide per 2 fino a quando d non è dispari
  while (d.isEven) {
    d = d >> 1; //Come a d ~/= 2 ma più veloce per numeri grandi
    s += 1;     //Conta quante volte è stato diviso per 2
  }

  //Effettua il test k volte
  for (int i = 0; i < k; i++) {
    BigInt a;

    //Sceglie un a casuale in [2, n-2]
    do {
      a = randomBigInt(n.bitLength) % (n - BigInt.from(4)) + BigInt.from(2);
    } while (a < BigInt.two || a >= n - BigInt.two);

    //Calcola a^d mod n
    BigInt x = modPow(a, d, n);
    if (x == BigInt.one || x == n - BigInt.one) continue;

    bool isPrime = false;
    for (int r = 1; r < s; r++) {
      x = (x * x) % n;
      if (x == n - BigInt.one) {
        isPrime = true;
        break;
      }
    }
    if (!isPrime) return false;
  }
  return true;
}

/// Genera un numero primo di bits bit
/// 
/// [bits] Numero di bit del numero primo da generare
/// 
/// Genera numero casuale fino a quando non è primo
BigInt generatePrime(int bits) {
  while (true) {
    BigInt p = randomBigInt(bits);
    if (p.isEven) p += BigInt.one;
    if (probablePrime(p, 10)) return p;
  }
}

/// Extended gcd to compute modular inverse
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