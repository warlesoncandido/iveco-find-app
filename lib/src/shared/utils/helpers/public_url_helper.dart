/// URL pública do Ativo gravada no QR Code: `{PUBLIC_URL}/a/{id}`.
///
/// `PUBLIC_URL` vem de `--dart-define=PUBLIC_URL`; ausente, cai no `BASE_URL`.
class PublicUrl {
  static const _publicUrl = String.fromEnvironment('PUBLIC_URL');
  static const _baseUrl = String.fromEnvironment('BASE_URL');

  /// Monta a URL do Ativo. [publicUrl] e [baseUrl] existem para teste; por padrão
  /// usam os dart-defines.
  static String ativo(
    String id, {
    String publicUrl = _publicUrl,
    String baseUrl = _baseUrl,
  }) {
    final origem = publicUrl.trim().isNotEmpty ? publicUrl.trim() : baseUrl.trim();
    final semBarra = origem.replaceAll(RegExp(r'/+$'), '');
    return '$semBarra/a/${Uri.encodeComponent(id)}';
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Inverso de [ativo]: extrai o id de um texto lido do QR (`{qualquer host}/a/{uuid}`).
  ///
  /// Aceita qualquer host (etiquetas impressas com outro `PUBLIC_URL` continuam
  /// valendo), barra final e query. Devolve `null` quando o texto não é etiqueta de Ativo.
  static String? idDoAtivo(String lido) {
    final uri = Uri.tryParse(lido.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    final segmentos = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segmentos.length < 2 || segmentos[segmentos.length - 2] != 'a') {
      return null;
    }
    final id = segmentos.last;
    return _uuid.hasMatch(id) ? id : null;
  }
}
