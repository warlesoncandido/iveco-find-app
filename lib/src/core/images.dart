class IvecoImages {
  static const String login = 'assets/images/login.png';
  static const String logo = 'assets/images/logo.png';
  static const String flagBr = 'assets/images/flag_br.png';
  static const String flagAr = 'assets/images/flag_ar.png';

  /// Bandeira do país pelo código (`X-Pais`); `null` para código sem imagem.
  static String? flag(String codigo) => switch (codigo) {
    'BR' => flagBr,
    'AR' => flagAr,
    _ => null,
  };
}
