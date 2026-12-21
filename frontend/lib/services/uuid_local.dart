import 'dart:math';

/// Identifiant UUID version 4 généré sur l'appareil (US07).
///
/// Chaque consultation saisie hors ligne reçoit le sien : deux postes ne
/// créent jamais le même, et un renvoi au serveur ne crée jamais de doublon.
String genererUuid() {
  final hasard = Random.secure();
  final octets = List<int>.generate(16, (_) => hasard.nextInt(256));

  octets[6] = (octets[6] & 0x0f) | 0x40; // version 4
  octets[8] = (octets[8] & 0x3f) | 0x80; // variante RFC 4122

  String hex(int debut, int fin) => octets
      .sublist(debut, fin)
      .map((octet) => octet.toRadixString(16).padLeft(2, '0'))
      .join();

  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
